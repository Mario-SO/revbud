import Appearance
import PullRequests
import SwiftUI

/// What is behind a line: whether it was added or removed, and the reviewer's pencil.
public struct LineBackground: View {
    private let kind: DiffLine.Kind
    private let mark: LineMark?
    private let hasBracket: Bool

    /// - Parameter hasBracket: Leave it out where one bracket goes beside two lines, and draw
    ///   `LineBracket` there.
    public init(_ kind: DiffLine.Kind, mark: LineMark?, hasBracket: Bool = true) {
        self.kind = kind
        self.mark = mark
        self.hasBracket = hasBracket
    }

    public var body: some View {
        // One shape in one colour, because there is one of these behind every line in view.
        Rectangle()
            .fill(LineShade(kind: kind, isCurrent: mark?.stage == .current))
            .overlay { LineBracket(hasBracket ? mark : nil) }
    }
}

/// The colour of what happened to a line, with the pencil's over it while the line is being marked.
private struct LineShade: ShapeStyle {
    let kind: DiffLine.Kind
    let isCurrent: Bool

    func resolve(in environment: EnvironmentValues) -> Color {
        let palette = environment.palette
        let change: (color: HexColor, opacity: Double)? = switch kind {
        case .unchanged: nil
        case .added: (palette.added, 0.12)
        case .removed: (palette.removed, 0.12)
        }
        guard isCurrent else { return change.map { Color($0.color).opacity($0.opacity) } ?? .clear }
        return Color(palette.pen, opacity: 0.17, over: change)
    }
}

extension Color {
    /// Two see-through colours as the one they make together.
    init(_ top: HexColor, opacity: Double, over below: (color: HexColor, opacity: Double)?) {
        guard let below else {
            self = Color(top).opacity(opacity)
            return
        }
        let rest = below.opacity * (1 - opacity)
        let sum = opacity + rest
        func mix(_ part: (HexColor) -> Double) -> Double { (part(top) * opacity + part(below.color) * rest) / sum }
        self.init(.sRGB, red: mix(\.red), green: mix(\.green), blue: mix(\.blue), opacity: sum)
    }
}

/// The part of the bracket beside one row. Nothing where there is no mark.
public struct LineBracket: View {
    private let mark: LineMark?

    public init(_ mark: LineMark?) {
        self.mark = mark
    }

    public var body: some View {
        MarkShape(mark: mark)
            .stroke(.palette(\.pen).opacity(mark?.stage.opacity ?? 0), lineWidth: mark?.stage.lineWidth ?? 0)
    }
}

extension LineMark {
    /// The same bracket, to paint beside a row.
    public func paintBracket(beside row: CGRect, in color: HexColor, on context: CGContext) {
        let path = Bracket(opens: opens, closes: closes, lineWidth: stage.lineWidth).path(in: row)
        context.addPath(path.cgPath)
        context.setStrokeColor(.of(color, opacity: stage.opacity))
        context.setLineWidth(stage.lineWidth)
        context.strokePath()
    }
}

/// Always there, and empty for most lines: a view that comes and goes costs more than this does.
private struct MarkShape: Shape {
    let mark: LineMark?

    func path(in rect: CGRect) -> Path {
        guard let mark else { return Path() }
        return Bracket(opens: mark.opens, closes: mark.closes, lineWidth: mark.stage.lineWidth).path(in: rect)
    }
}

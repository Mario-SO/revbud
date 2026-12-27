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
        ZStack {
            switch kind {
            case .unchanged: Color.clear
            case .added: Rectangle().fill(.palette(\.added)).opacity(0.12)
            case .removed: Rectangle().fill(.palette(\.removed)).opacity(0.12)
            }

            if let mark {
                if mark.stage == .current {
                    Rectangle().fill(.palette(\.pen)).opacity(0.17)
                }
                if hasBracket { LineBracket(mark) }
            }
        }
    }
}

/// The part of the bracket beside one row.
public struct LineBracket: View {
    private let mark: LineMark

    public init(_ mark: LineMark) {
        self.mark = mark
    }

    public var body: some View {
        Bracket(opens: mark.opens, closes: mark.closes, lineWidth: mark.stage.lineWidth)
            .stroke(.palette(\.pen), lineWidth: mark.stage.lineWidth)
            .opacity(mark.stage.opacity)
    }
}

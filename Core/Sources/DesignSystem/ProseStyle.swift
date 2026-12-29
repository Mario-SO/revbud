import Appearance
import PullRequests
import SwiftUI

extension Palette {
    /// What opens something when it is clicked. Not the pen, which is for the reviewer's marks.
    public var link: HexColor { syntax(near: 215) }

    fileprivate var important: HexColor { syntax(near: 270) }
    fileprivate var warning: HexColor { syntax(near: 35) }

    /// Which role is blue differs from theme to theme, but nearly all have some blue.
    private func syntax(near hue: Double) -> HexColor {
        func distance(_ color: HexColor) -> Double {
            guard let its = color.hue else { return .infinity }
            let apart = abs(its - hue)
            // Of two blues, the brighter one looks more like a link.
            return min(apart, 360 - apart) - color.strength * 40
        }
        // In the order of the roles, so that two that are as close don't take turns.
        return SyntaxRole.allCases.compactMap { syntax[$0] }.min { distance($0) < distance($1) } ?? text
    }
}

private extension HexColor {
    /// How far it is from grey.
    var strength: Double { max(red, green, blue) - min(red, green, blue) }

    /// In degrees. Nil for what is nearly grey.
    var hue: Double? {
        let (most, range) = (max(red, green, blue), strength)
        guard range > 0.15 else { return nil }
        let sixth = most == red ? (green - blue) / range : most == green ? (blue - red) / range + 2 : (red - green) / range + 4
        return (sixth * 60 + 360).truncatingRemainder(dividingBy: 360)
    }
}

extension Prose.Alert {
    public var label: LocalizedStringKey {
        switch self {
        case .note: "Note"
        case .tip: "Tip"
        case .important: "Important"
        case .warning: "Warning"
        case .caution: "Caution"
        }
    }

    public var symbol: String {
        switch self {
        case .note: "info.circle"
        case .tip: "lightbulb"
        case .important: "exclamationmark.bubble"
        case .warning: "exclamationmark.triangle"
        case .caution: "exclamationmark.octagon"
        }
    }

    public var color: KeyPath<Palette, HexColor> & Sendable {
        switch self {
        case .note: \.link
        case .tip: \.added
        case .important: \.important
        case .warning: \.warning
        case .caution: \.removed
        }
    }
}

/// Code that someone put in a comment, in the colours a diff has. It is one text, so that several
/// lines can be selected.
public struct CodeSnippet: View {
    private let file: ChangedFile

    @Environment(\.palette) private var palette
    @Environment(\.syntaxHighlighter) private var highlighter
    @State private var highlights = SyntaxHighlights.none

    /// - Parameter language: As it was named there, such as "ts" or "typescript".
    public init(_ code: String, language: String?) {
        let lines = code.split(separator: "\n", omittingEmptySubsequences: false).enumerated().map { index, text in
            DiffLine.unchanged(String(text), old: index + 1, new: index + 1)
        }
        // The highlighter goes by the name of a file.
        file = ChangedFile(path: "code.\(language ?? "txt")", additions: 0, deletions: 0, content: .hunks([Hunk(lines: lines)]))
    }

    public var body: some View {
        Text(colored)
            .foregroundStyle(.palette(\.text))
            .task(id: file) { highlights = await highlighter.highlight(file) }
    }

    private var colored: AttributedString {
        var code = AttributedString()
        for (index, line) in file.hunks.flatMap(\.lines).enumerated() {
            if index > 0 { code += AttributedString("\n") }
            for piece in CodePiece.pieces(of: line.text, spans: highlights[line.id], changes: [], matches: [], tabWidth: 4) {
                var text = AttributedString(piece.text)
                if let role = piece.role { text.foregroundColor = Color(palette.color(for: role)) }
                code += text
            }
        }
        return code
    }
}

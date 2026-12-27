import Appearance
import PullRequests
import SwiftUI

/// One line of code in the colours of the current palette.
public struct CodeText: View {
    private let line: DiffLine
    private let spans: [SyntaxHighlights.Span]

    @Environment(\.palette) private var palette

    public init(_ line: DiffLine, in highlights: SyntaxHighlights = .none) {
        self.line = line
        self.spans = highlights[line.id]
    }

    public var body: some View {
        Text(colored)
            .foregroundStyle(.palette(\.text))
    }

    /// An empty line still needs a character, or it would have no height.
    private var colored: AttributedString {
        guard !line.text.isEmpty else { return AttributedString(" ") }

        let text = line.text
        var colored = AttributedString()
        var end = text.startIndex

        for span in spans {
            guard let range = Range(NSRange(span.range), in: text), range.lowerBound >= end else { continue }

            var piece = AttributedString(text[range])
            piece.foregroundColor = Color(palette.color(for: span.role))

            colored += AttributedString(text[end..<range.lowerBound])
            colored += piece
            end = range.upperBound
        }

        return colored + AttributedString(text[end...])
    }
}

extension EnvironmentValues {
    @Entry public var syntaxHighlighter: any SyntaxHighlighter = PlainText()
}

/// Finds nothing, which draws every line in the palette's text colour.
private struct PlainText: SyntaxHighlighter {
    func highlight(_ file: ChangedFile) async -> SyntaxHighlights { .none }
}

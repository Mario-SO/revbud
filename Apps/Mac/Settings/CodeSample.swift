import Appearance
import DesignSystem
import PullRequests
import SwiftUI

/// A small change, drawn with the same text as a real diff.
struct CodeSample: View {
    @Environment(\.codeStyle) private var style

    private let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)

    var body: some View {
        Group {
            if style.isSplit {
                HStack(spacing: 0) {
                    side([Sample.top, Sample.removed, nil, Sample.bottom])
                    Divider()
                    side([Sample.top, Sample.added, Sample.second, Sample.bottom])
                }
            } else {
                side([Sample.top, Sample.removed, Sample.added, Sample.second, Sample.bottom])
            }
        }
        .padding(.vertical, 8)
        .fixedSize(horizontal: false, vertical: true)
        .clipShape(shape)
        .overlay { shape.strokeBorder(.palette(\.text).opacity(0.12)) }
        .accessibilityElement()
        .accessibilityLabel("A sample of a change in this style")
    }

    private func side(_ lines: [DiffLine?]) -> some View {
        VStack(spacing: 0) {
            ForEach(lines.indices, id: \.self) { index in
                if let line = lines[index] { SampleLine(line: line) } else { SampleLine(line: Sample.top).hidden() }
            }
        }
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        .clipped()
    }
}

private struct SampleLine: View {
    let line: DiffLine

    @Environment(\.codeStyle) private var style

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(verbatim: "\(line.newNumber ?? line.oldNumber ?? 0)")
                .font(style.font(scaledBy: 0.88))
                .foregroundStyle(color)
                .frame(minWidth: 30, alignment: .trailing)
                .padding(.trailing, 12)
            CodeText(
                line, in: Sample.highlights,
                changes: style.showsWordChanges ? Sample.changes[line.id] ?? [] : [], tabWidth: style.tabWidth
            )
                .font(style.font)
                .lineLimit(1)
                .fixedSize()
        }
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 2.5)
        .background { LineBackground(line.kind, mark: nil) }
    }

    private var color: PaletteStyle {
        switch line.kind {
        case .unchanged: .palette(\.secondaryText)
        case .added: .palette(\.added)
        case .removed: .palette(\.removed)
        }
    }
}

/// The lines start with a tab, to show its width.
private enum Sample {
    static let top = DiffLine.unchanged("func deliver(_ job: Job) async throws {", old: 41, new: 41)
    static let removed = DiffLine.removed("\ttry await send(job)", old: 42)
    static let added = DiffLine.added("\ttry await retry(job, times: 3)", new: 42)
    static let second = DiffLine.added("\tlog(\"sent\")", new: 43)
    static let bottom = DiffLine.unchanged("}", old: 43, new: 44)

    static let highlights = SyntaxHighlights([
        top.id: spans(in: top, [("func", .keyword), ("deliver", .function), ("Job", .type), ("async throws", .keyword)]),
        removed.id: spans(in: removed, [("try await", .keyword), ("send", .function)]),
        added.id: spans(in: added, [("try await", .keyword), ("retry", .function), ("times", .property), ("3", .number)]),
        second.id: spans(in: second, [("log", .function), ("\"sent\"", .string)]),
    ])

    static let changes = [
        removed.id: [range(of: "send", in: removed)].compactMap(\.self),
        added.id: [range(of: "retry", in: added), range(of: ", times: 3", in: added)].compactMap(\.self),
    ]

    private static func spans(in line: DiffLine, _ pieces: [(String, SyntaxRole)]) -> [SyntaxHighlights.Span] {
        pieces.compactMap { text, role in range(of: text, in: line).map { SyntaxHighlights.Span($0, role) } }
    }

    private static func range(of text: String, in line: DiffLine) -> Range<Int>? {
        line.text.range(of: text).flatMap { Range(NSRange($0, in: line.text)) }
    }
}

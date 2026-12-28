import Appearance
import DesignSystem
import PullRequests
import SwiftUI

/// A small change, drawn with the same text as a real diff.
struct CodeSample: View {
    enum Content: Equatable {
        /// With a comment from the reviewer, in the accent.
        case marked
        /// With all that the choices about reading are about.
        case whole(hidesWhitespace: Bool, showsWholeFiles: Bool, showsDiscussions: Bool)
    }

    private let content: Content

    @Environment(\.codeStyle) private var style
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    private let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)

    init(_ content: Content) { self.content = content }

    var body: some View {
        ZStack(alignment: .top) {
            // As tall as it ever gets, or the switches under it would move as they are clicked.
            if content != .marked { list(of: Self.tallest).hidden() }
            list(of: rows).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 8)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .clipShape(shape)
        .overlay { shape.strokeBorder(.palette(\.text).opacity(0.12)) }
        .animation(reducesMotion ? nil : .smooth(duration: 0.18), value: rows)
        .accessibilityElement()
        .accessibilityLabel("A sample of a change in this style")
    }

    private func list(of rows: [Row]) -> some View {
        VStack(spacing: 0) {
            ForEach(rows) { row in
                view(of: row).transition(.opacity)
            }
        }
    }

    // MARK: Rows

    private static let tallest: [Row] = [
        .line(Sample.before), .line(Sample.top), .line(Sample.removed), .line(Sample.added), .line(Sample.second), .discussion,
        .line(Sample.movedBefore), .line(Sample.movedAfter), .line(Sample.bottom),
    ]

    private enum Row: Hashable, Identifiable {
        case line(DiffLine)
        case pair(DiffLine?, DiffLine?)
        case gap(String)
        case comment, discussion

        var id: Self { self }
    }

    private var rows: [Row] {
        switch content {
        case .marked:
            return change + [.comment, .line(Sample.bottom)]
        case .whole(let hidesWhitespace, let showsWholeFiles, let showsDiscussions):
            let moved: [Row] = hidesWhitespace ? [.line(Sample.moved)] : replaced(Sample.movedBefore, by: [Sample.movedAfter])
            return (showsWholeFiles ? [.line(Sample.before)] : [.gap("40 unchanged lines")])
                + change + (showsDiscussions ? [.discussion] : []) + moved + [.line(Sample.bottom)]
        }
    }

    private var change: [Row] { [.line(Sample.top)] + replaced(Sample.removed, by: [Sample.added, Sample.second]) }

    private func replaced(_ old: DiffLine, by new: [DiffLine]) -> [Row] {
        guard style.isSplit else { return [.line(old)] + new.map(Row.line) }
        return new.enumerated().map { .pair($0 == 0 ? old : nil, $1) }
    }

    @ViewBuilder
    private func view(of row: Row) -> some View {
        switch row {
        case .line(let line) where style.isSplit: halves(line, line)
        case .line(let line): SampleLine(line: line, mark: mark(on: line))
        case .pair(let old, let new): halves(old, new)
        case .gap(let words):
            // As tall as the line that takes its place.
            SampleLine(line: Sample.top, mark: nil).hidden()
                .overlay(alignment: .leading) {
                    Text(words)
                        .font(.system(size: 11))
                        .foregroundStyle(.palette(\.secondaryText))
                        .padding(.leading, 42)
                }
                .clipped()
                .background(.palette(\.raised).opacity(0.6))
        case .comment:
            note {
                TiedCommentNumber(1, tieLength: 17)
                Text("Give up after five tries?").padding(.top, 9)
            }
        case .discussion:
            note {
                Text("mona").fontWeight(.semibold).padding(.leading, 42)
                Text("Three is not much, is it?")
            }
            .frame(height: 32)
            .overlay(alignment: .leading) { Rectangle().fill(.palette(\.text).opacity(0.2)).frame(width: 2) }
        }
    }

    private func note(@ViewBuilder words: () -> some View) -> some View {
        HStack(alignment: .top, spacing: 7, content: words)
            .font(.system(size: 12.5))
            .foregroundStyle(.palette(\.text))
            .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
            .padding(.bottom, content == .marked ? 8 : 0)
            .background(.palette(\.raised))
            .overlay(alignment: .top) { Divider() }
            .overlay(alignment: .bottom) { Divider() }
    }

    private func halves(_ old: DiffLine?, _ new: DiffLine?) -> some View {
        HStack(spacing: 0) {
            half(old, mark: old.flatMap(mark) ?? new.flatMap(mark), isOld: true)
            Divider()
            half(new, mark: nil, isOld: false)
        }
    }

    @ViewBuilder
    private func half(_ line: DiffLine?, mark: LineMark?, isOld: Bool) -> some View {
        if let line {
            SampleLine(line: line, mark: mark, isOld: isOld).clipped()
        } else {
            SampleLine(line: Sample.top, mark: nil).hidden()
                .background(.palette(\.text).opacity(0.03))
                .overlay { LineBackground(.unchanged, mark: mark) }
                .clipped()
        }
    }

    private func mark(on line: DiffLine) -> LineMark? {
        guard content == .marked, [Sample.added.id, Sample.second.id].contains(line.id) else { return nil }
        return LineMark(.saved, opens: line.id == Sample.added.id, closes: false)
    }
}

private struct SampleLine: View {
    let line: DiffLine
    let mark: LineMark?
    var isOld = false

    @Environment(\.codeStyle) private var style

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(verbatim: "\((isOld ? line.oldNumber : line.newNumber) ?? line.oldNumber ?? 0)")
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
        .background { LineBackground(line.kind, mark: mark) }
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
    static let before = DiffLine.unchanged("/// Sends a job to whoever asked for it.", old: 40, new: 40)
    static let top = DiffLine.unchanged("func deliver(_ job: Job) async throws {", old: 41, new: 41)
    static let removed = DiffLine.removed("\ttry await send(job)", old: 42)
    static let added = DiffLine.added("\ttry await retry(job, times: 3)", new: 42)
    static let second = DiffLine.added("\tlog(\"sent\")", new: 43)
    /// Only its indent is different.
    static let movedBefore = DiffLine.removed("\t\tjob.finish()", old: 43)
    static let movedAfter = DiffLine.added("\tjob.finish()", new: 44)
    static let moved = DiffLine.unchanged("\tjob.finish()", old: 43, new: 44)
    static let bottom = DiffLine.unchanged("}", old: 44, new: 45)

    static let highlights = SyntaxHighlights([
        before.id: spans(in: before, [("/// Sends a job to whoever asked for it.", .comment)]),
        top.id: spans(in: top, [("func", .keyword), ("deliver", .function), ("Job", .type), ("async throws", .keyword)]),
        removed.id: spans(in: removed, [("try await", .keyword), ("send", .function)]),
        added.id: spans(in: added, [("try await", .keyword), ("retry", .function), ("times", .property), ("3", .number)]),
        second.id: spans(in: second, [("log", .function), ("\"sent\"", .string)]),
        movedBefore.id: spans(in: movedBefore, [("finish", .function)]),
        // The one that counts as unchanged goes by the same number.
        movedAfter.id: spans(in: movedAfter, [("finish", .function)]),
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

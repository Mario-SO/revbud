import DesignSystem
import PullRequests
import SwiftUI

/// The old line beside the new one. One bracket runs down the left of both, so it can go on into
/// the comment below.
struct SplitRow: View {
    let path: String
    let pair: LinePair
    let old: LineLook?
    let new: LineLook?
    let mark: LineMark?
    let marks: LineMarks
    let lines: LineMap

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            half(pair.old, look: old, number: pair.old?.oldNumber)
            Rectangle().fill(.palette(\.text).opacity(0.08)).frame(width: 1)
            half(pair.new, look: new, number: pair.new?.newNumber)
        }
        .fixedSize(horizontal: false, vertical: true)
        .overlay { if let mark { LineBracket(mark).allowsHitTesting(false) } }
        .modifier(UnchangedLine(pair: pair, path: path, lines: lines))
    }

    private func half(_ line: DiffLine?, look: LineLook?, number: Int?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            if let line, let look {
                LineNumber(number, of: line.kind).padding(.leading, 4)
                LineCode(line: line, look: look)
            }
        }
        .padding(.vertical, LineRow.margin)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            if let line {
                LineBackground(line.kind, mark: marks[line], hasBracket: false)
            } else {
                Rectangle().fill(.palette(\.text).opacity(0.03))
            }
        }
        .contentShape(.rect)
        .modifier(ChangedLine(line: line, path: path, lines: lines))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(line?.accessibilityLabel ?? "")
        .accessibilityHidden(line == nil)
    }
}

/// An unchanged line is the same line on both sides, so the whole row stands for it.
private struct UnchangedLine: ViewModifier {
    let pair: LinePair
    let path: String
    let lines: LineMap

    func body(content: Content) -> some View {
        if let line = pair.new, line.kind == .unchanged {
            content.line(line.id, of: path, in: lines)
        } else {
            content
        }
    }
}

private struct ChangedLine: ViewModifier {
    let line: DiffLine?
    let path: String
    let lines: LineMap

    func body(content: Content) -> some View {
        if let line, line.kind != .unchanged {
            content.line(line.id, of: path, in: lines)
        } else {
            content
        }
    }
}

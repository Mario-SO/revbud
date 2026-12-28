import PullRequests

/// What someone means by pointing at a line with a finger, which is too wide to pick lines one by one.
extension Passage {
    /// The statement at a line: one that opens a block goes on to its end, and any other line takes
    /// along those around it that were changed with it.
    public init?(statementAt position: LinePosition, in file: ChangedFile) {
        guard
            let lines = file.hunks.lazy.map(\.lines).first(where: { $0.contains { $0.id == position } }),
            let index = lines.firstIndex(where: { $0.id == position })
        else { return nil }

        let block = lines.block(from: index) ?? lines.neighbours(of: index)
        self.init(in: file, from: lines[block.lowerBound].id, to: lines[block.upperBound].id)
    }

    /// The change at a line: every added and removed line around it, up to the first untouched one.
    /// `nil` when that line was not changed.
    public init?(changeAt position: LinePosition, in file: ChangedFile) {
        guard
            let lines = file.hunks.lazy.map(\.lines).first(where: { $0.contains { $0.id == position } }),
            let index = lines.firstIndex(where: { $0.id == position }), lines[index].kind != .unchanged
        else { return nil }

        let first = lines[..<index].lastIndex { $0.kind == .unchanged }.map { $0 + 1 } ?? 0
        let last = lines[index...].firstIndex { $0.kind == .unchanged }.map { $0 - 1 } ?? lines.count - 1
        self.init(in: file, from: lines[first].id, to: lines[last].id)
    }
}

private extension [DiffLine] {
    /// From a line that ends with an open bracket to the one that closes it.
    func block(from index: Int) -> ClosedRange<Int>? {
        let start = self[index]
        guard let last = start.text.last(where: { !$0.isWhitespace }), "{([:".contains(last), !start.isBlank else { return nil }

        // Lines of the other side are not part of this block.
        let sameSide = { (line: DiffLine) in start.kind == .unchanged || line.kind == .unchanged || line.kind == start.kind }
        var end = index
        for (offset, line) in self[(index + 1)...].enumerated() where sameSide(line) && !line.isBlank {
            if line.indent > start.indent {
                end = index + 1 + offset
            } else {
                // Python closes a block with nothing.
                if line.indent == start.indent, line.closesBlock { end = index + 1 + offset }
                break
            }
        }
        return end > index ? index...end : nil
    }

    /// The lines around one that were changed the same way and are not further out.
    func neighbours(of index: Int) -> ClosedRange<Int> {
        let line = self[index]
        guard !line.isBlank, line.kind != .unchanged else { return index...index }

        let belongs = { (other: DiffLine) in other.kind == line.kind && !other.isBlank && other.indent >= line.indent }
        let first = self[..<index].lastIndex { !belongs($0) }.map { $0 + 1 } ?? 0
        let last = self[index...].firstIndex { !belongs($0) }.map { $0 - 1 } ?? count - 1
        return first...Swift.max(last, index)
    }
}

private extension DiffLine {
    var indent: Int { text.prefix { $0 == " " || $0 == "\t" }.count }
    var isBlank: Bool { text.allSatisfy(\.isWhitespace) }
    var closesBlock: Bool { text.first { !$0.isWhitespace }.map("})]".contains) == true || text.trimmed.hasPrefix("end") }
}

private extension String {
    var trimmed: Substring { drop(while: \.isWhitespace) }
}

/// Which words changed inside the lines that were edited.
///
/// A diff shows an edited line as one line removed and one added, and leaves finding the
/// difference to the reader. This finds it, but only where the two lines still have most of
/// their text in common: marking nearly all of a line says no more than its colour does.
public struct WordChanges: Hashable, Sendable {
    public static let none = WordChanges([:])

    /// A block with more lines than this on a side was rewritten, not edited.
    private static let mostLines = 40

    private let ranges: [LinePosition: [Range<Int>]]

    private init(_ ranges: [LinePosition: [Range<Int>]]) {
        self.ranges = ranges
    }

    public init(in file: ChangedFile) {
        var ranges: [LinePosition: [Range<Int>]] = [:]

        for hunk in file.hunks {
            for (removed, added) in hunk.edits where max(removed.count, added.count) <= Self.mostLines {
                var words = Words()
                let old = removed.map { words.line($0) }
                let new = added.map { words.line($0) }

                for (old, new) in pairs(old, new) {
                    guard let changes = old.changes(to: new) else { continue }
                    ranges[old.position] = changes.old
                    ranges[new.position] = changes.new
                }
            }
        }
        self.ranges = ranges
    }

    /// UTF-16 ranges from the start of the line, in order, never overlapping, merged when only
    /// whitespace is between them.
    public subscript(position: LinePosition) -> [Range<Int>] { ranges[position] ?? [] }
}

private extension Hunk {
    /// Each run of removed lines with the run of added lines that took its place.
    var edits: [(removed: ArraySlice<DiffLine>, added: ArraySlice<DiffLine>)] {
        var edits: [(removed: ArraySlice<DiffLine>, added: ArraySlice<DiffLine>)] = []
        var rest = lines[...]

        while let start = rest.firstIndex(where: { $0.kind == .removed }) {
            let removed = rest[start...].prefix { $0.kind == .removed }
            let added = rest[removed.endIndex...].prefix { $0.kind == .added }

            if !added.isEmpty { edits.append((removed, added)) }
            rest = rest[added.endIndex...]
        }
        return edits
    }
}

/// Finds which removed line became which added line: the pairs that have the most in common
/// altogether, without any two of them crossing.
private func pairs(_ old: [Line], _ new: [Line]) -> [(Line, Line)] {
    let likeness = old.map { old in new.map { old.likeness(to: $0) } }

    // best[i][j] is the most that the lines from i and j onwards can have in common.
    var best = Array(repeating: Array(repeating: 0.0, count: new.count + 1), count: old.count + 1)

    for i in old.indices.reversed() {
        for j in new.indices.reversed() {
            let paired = likeness[i][j] >= Line.leastLikeness ? likeness[i][j] + best[i + 1][j + 1] : 0
            best[i][j] = max(paired, best[i + 1][j], best[i][j + 1])
        }
    }

    var pairs: [(Line, Line)] = []
    var (i, j) = (0, 0)

    while i < old.count, j < new.count {
        if likeness[i][j] >= Line.leastLikeness, best[i][j] == likeness[i][j] + best[i + 1][j + 1] {
            pairs.append((old[i], new[j]))
            (i, j) = (i + 1, j + 1)
        } else if best[i][j] == best[i + 1][j] {
            i += 1
        } else {
            j += 1
        }
    }
    return pairs
}

/// Cuts lines into words, and numbers each different word so that comparing two is cheap.
private struct Words {
    /// Past this a line is data, and comparing it would take longer than anyone looks at it.
    private static let mostWords = 400

    private var numbers: [Substring: Int] = [:]

    mutating func line(_ line: DiffLine) -> Line {
        let text = line.text
        var words: [Word] = []
        var start = text.startIndex
        var offset = 0

        while start < text.endIndex {
            guard words.count < Self.mostWords else { return Line(position: line.id, words: []) }

            let kind = Kind(text[start])
            var end = text.index(after: start)
            if kind != .sign {
                while end < text.endIndex, Kind(text[end]) == kind { end = text.index(after: end) }
            }

            let word = text[start..<end]
            let number = numbers[word] ?? numbers.count
            numbers[word] = number

            let length = word.utf16.count
            words.append(Word(number: number, range: offset..<offset + length, isSpace: kind == .space))
            offset += length
            start = end
        }
        return Line(position: line.id, words: words)
    }

    private enum Kind {
        case word, space, sign

        init(_ character: Character) {
            self =
                if character.isLetter || character.isNumber || character == "_" { .word }
                else if character.isWhitespace { .space }
                else { .sign }
        }
    }
}

private struct Word {
    let number: Int
    let range: Range<Int>
    let isSpace: Bool
}

private struct Line {
    /// How much of their text two lines must share to count as one line, edited.
    static let leastLikeness = 0.5

    let position: LinePosition
    let words: [Word]

    /// The words in the order of their numbers, for counting what two lines share.
    private let sorted: [Word]
    private let length: Int

    init(position: LinePosition, words: [Word]) {
        self.position = position
        self.words = words
        sorted = words.filter { !$0.isSpace }.sorted { $0.number < $1.number }
        length = sorted.reduce(0) { $0 + $1.range.count }
    }

    /// The share of the text that is in both lines, from 0 to 1, wherever in the line it is.
    func likeness(to other: Line) -> Double {
        var shared = 0
        var (i, j) = (0, 0)

        while i < sorted.count, j < other.sorted.count {
            let (mine, theirs) = (sorted[i], other.sorted[j])

            if mine.number == theirs.number { shared += mine.range.count }
            if mine.number <= theirs.number { i += 1 }
            if theirs.number <= mine.number { j += 1 }
        }
        return share(shared, with: other)
    }

    /// What to mark in each line, or `nil` when the words are the same but in such another order
    /// that too little stays unmarked.
    func changes(to other: Line) -> (old: [Range<Int>], new: [Range<Int>])? {
        let difference = other.words.map(\.number).difference(from: words.map(\.number))
        var removed = Set<Int>()
        var inserted = Set<Int>()

        for change in difference {
            switch change {
            case .remove(let offset, _, _): removed.insert(offset)
            case .insert(let offset, _, _): inserted.insert(offset)
            }
        }

        let kept = words.indices.reduce(0) { kept, index in
            words[index].isSpace || removed.contains(index) ? kept : kept + words[index].range.count
        }
        guard share(kept, with: other) >= Self.leastLikeness else { return nil }

        return (ranges(of: removed), other.ranges(of: inserted))
    }

    private func share(_ length: Int, with other: Line) -> Double {
        let total = self.length + other.length
        return total == 0 ? 0 : Double(2 * length) / Double(total)
    }

    private func ranges(of changed: Set<Int>) -> [Range<Int>] {
        var ranges: [Range<Int>] = []
        /// Whether everything since the last range is whitespace.
        var continues = false

        for (index, word) in words.enumerated() {
            if changed.contains(index) {
                if continues, let last = ranges.popLast() {
                    ranges.append(last.lowerBound..<word.range.upperBound)
                } else {
                    ranges.append(word.range)
                }
                continues = true
            } else if !word.isSpace {
                continues = false
            }
        }
        return ranges
    }
}

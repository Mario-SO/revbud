/// A text to look in, prepared once so that looking stays fast on every letter typed.
public struct FuzzyText: Hashable, Sendable {
    fileprivate let characters: [Character]
    /// What a letter earns for where it is, on top of being found.
    fileprivate let starts: [Int]
    fileprivate let places: [Int]

    public init(_ text: String) {
        self.init(text, nameStart: nil)
    }

    /// In a path, letters of the file's name are worth more than letters of its folders.
    public init(path: String) {
        self.init(path, nameStart: path.lastIndex(of: "/").map { path.distance(from: path.startIndex, to: $0) + 1 } ?? 0)
    }

    private init(_ text: String, nameStart: Int?) {
        let letters = Array(text)

        characters = letters.map(\.folded)
        starts = letters.indices.map { Worth.start(at: $0, in: letters) }
        places = letters.indices.map { index in nameStart.map { index >= $0 } == true ? Worth.inName : 0 }
    }

    fileprivate var length: Int { characters.count }
}

/// Where the letters someone typed are in a text, and how good a find it is.
public struct FuzzyMatch: Hashable, Sendable {
    public let score: Int
    /// The letters that were found, counted in characters from the start of the text.
    public let offsets: Set<Int>
}

/// Letters to find in the order they were typed, with anything in between: `rsw` finds
/// `ReviewSidebarWidth`. Words apart can be in any order, so `user api` finds `api/user.ts`.
public struct FuzzyPattern: Hashable, Sendable {
    private let words: [[Character]]

    public init(_ text: String) {
        words = text.split(whereSeparator: \.isWhitespace).map { $0.map(\.folded) }
    }

    public var isEmpty: Bool { words.isEmpty }

    /// `nil` when a letter is missing. An empty pattern is in every text.
    public func match(in text: FuzzyText) -> FuzzyMatch? {
        var score = 0
        var offsets: Set<Int> = []

        for word in words {
            guard let match = Self.match(word, in: text) else { return nil }
            score += match.score
            offsets.formUnion(match.offsets)
        }
        return FuzzyMatch(score: score, offsets: offsets)
    }

    /// What matches, best first. Between equals the shorter one wins, then the earlier one.
    public func ranked<Item>(
        _ items: [Item],
        by text: (Item) -> FuzzyText
    ) -> [(item: Item, match: FuzzyMatch)] {
        items.enumerated()
            .compactMap { index, item in
                let text = text(item)
                return match(in: text).map { (item: item, match: $0, length: text.length, index: index) }
            }
            .sorted { ($1.match.score, $0.length, $0.index) < ($0.match.score, $1.length, $1.index) }
            .map { ($0.item, $0.match) }
    }
}

private extension FuzzyPattern {
    /// The best way to end at a letter, and which letter came before it.
    struct Step {
        var score: Int
        var previous: Int
    }

    /// Tries every way to place the letters, because the first is often not the best: `test` in
    /// `latest/test.ts` is the whole word, not the end of the folder.
    static func match(_ word: [Character], in text: FuzzyText) -> FuzzyMatch? {
        guard text.characters.hasInOrder(word) else { return nil }

        let none = Int.min / 2
        var steps: [[Step]] = []

        for (row, letter) in word.enumerated() {
            var current = Array(repeating: Step(score: none, previous: -1), count: text.length)
            // The best earlier letter that isn't right before this one, less the gap since.
            var distant = Step(score: none, previous: -1)

            for index in row..<text.length {
                if row > 0, index > 1 {
                    let opened = steps[row - 1][index - 2].score - Worth.gap
                    distant.score -= Worth.longerGap
                    if opened > distant.score { distant = Step(score: opened, previous: index - 2) }
                }
                guard text.characters[index] == letter else { continue }

                let worth = Worth.letter + text.places[index] + text.starts[index]
                if row == 0 {
                    current[index].score = worth + text.starts[index]
                } else {
                    let next = Step(score: steps[row - 1][index - 1].score + Worth.together, previous: index - 1)
                    let best = next.score >= distant.score ? next : distant
                    if best.score > none / 2 { current[index] = Step(score: best.score + worth, previous: best.previous) }
                }
            }
            steps.append(current)
        }

        guard let last = steps.last,
              let end = last.indices.max(by: { last[$0].score < last[$1].score }), last[end].score > none / 2
        else { return nil }

        var offsets: Set<Int> = []
        var index = end
        for row in steps.reversed() {
            offsets.insert(index)
            index = row[index].previous
        }
        return FuzzyMatch(score: last[end].score, offsets: offsets)
    }
}

extension Sequence where Element == Character {
    func hasInOrder(_ letters: some Collection<Character>) -> Bool {
        var rest = letters[...]
        for character in self where character == rest.first {
            rest = rest.dropFirst()
            if rest.isEmpty { return true }
        }
        return rest.isEmpty
    }
}

/// How much each quality of a match counts against the others.
private enum Worth {
    static let letter = 16
    /// Right after the letter before it.
    static let together = 12
    static let wordStart = 10
    static let humpStart = 8
    static let inName = 6
    static let gap = 3
    static let longerGap = 1

    /// `p` starts a word in `src/parser` and `my-parser`, and a hump in `myParser`.
    static func start(at index: Int, in letters: [Character]) -> Int {
        let letter = letters[index]
        guard letter.isLetter || letter.isNumber else { return 0 }
        guard index > 0 else { return wordStart }

        let previous = letters[index - 1]
        if !previous.isLetter, !previous.isNumber { return wordStart }
        if letter.isNumber { return previous.isNumber ? 0 : humpStart }
        guard letter.isUppercase else { return 0 }

        // The S of `HTTPServer` starts a hump too.
        let isBeforeSmallLetter = letters.indices.contains(index + 1) && letters[index + 1].isLowercase
        return !previous.isUppercase || isBeforeSmallLetter ? humpStart : 0
    }
}

private extension Character {
    /// The same for capitals and small letters.
    var folded: Character { lowercased().first ?? self }
}

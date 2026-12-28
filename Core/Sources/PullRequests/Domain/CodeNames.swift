/// The names in some code, for writing down what someone says about it. Nobody says
/// "countAttempt" in a way that dictation spells right: it hears "count attempt".
public struct CodeNames: Hashable, Sendable {
    /// Every name, in the order they come in the code.
    public let all: [String]

    public init(in lines: [DiffLine]) {
        var known: Set<String> = []
        all = lines.flatMap { $0.text.names }.filter { known.insert($0).inserted }
    }

    /// The same words with the names spelled as in the code. Only names of several words are
    /// looked for: "send" may just as well be the verb.
    public func spelled(in words: String) -> String {
        let spoken = Dictionary(
            all.map { ($0.words, $0) }.filter { $0.0.count > 1 },
            uniquingKeysWith: { first, _ in first }
        )
        guard let longest = spoken.keys.map(\.count).max() else { return words }

        let parts = words.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
        var result: [String] = []
        var index = 0
        while index < parts.count {
            let match = stride(from: min(longest, parts.count - index), to: 1, by: -1).lazy.compactMap { count -> (Int, String)? in
                let run = parts[index..<(index + count)]
                // A name doesn't go on after a comma.
                guard run.dropLast().allSatisfy({ $0.last?.isLetter == true || $0.last?.isNumber == true }) else { return nil }
                let last = run[index + count - 1]
                let ending = String(last.reversed().prefix { !$0.isLetter && !$0.isNumber }.reversed())
                let heard = run.map { $0.lowercased().filter { $0.isLetter || $0.isNumber } }
                return spoken[heard].map { (count, $0 + ending) }
            }.first

            result.append(match?.1 ?? parts[index])
            index += match?.0 ?? 1
        }
        return result.joined(separator: " ")
    }
}

private extension String {
    /// `countAttempt`, `max_tries` and `JSON`, but no numbers.
    var names: [String] {
        let words: [Substring] = split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "_" })
        return words.filter { $0.count > 2 && $0.first?.isNumber == false }.map { String($0) }
    }

    /// `countAttempt` is "count attempt", and `parseJSONBody` is "parse json body".
    var words: [String] {
        var words: [String] = []
        var word = ""
        let letters = Array(self)
        for (index, letter) in letters.enumerated() {
            let startsWord = letter.isUppercase && index > 0
                && (!letters[index - 1].isUppercase || (index + 1 < letters.count && letters[index + 1].isLowercase))
            if letter == "_" || startsWord, !word.isEmpty {
                words.append(word)
                word = ""
            }
            if letter != "_" { word += letter.lowercased() }
        }
        return word.isEmpty ? words : words + [word]
    }
}

/// The keys typed so far. Commands can take more than one key, and a number before them says how
/// many times.
public struct KeySequence: Hashable, Sendable {
    public enum Reading: Hashable, Sendable {
        case command(ReadingCommand)
        /// More keys are needed.
        case unfinished
        /// These keys do nothing, so they are for someone else.
        case nothing
    }

    private var count: Int?
    private var strokes: [Keystroke] = []

    public init() {}

    public var isEmpty: Bool { count == nil && strokes.isEmpty }

    /// What was typed, to show while more is needed.
    public var text: String {
        (count.map(String.init) ?? "") + strokes.map { ($0.isControl ? "⌃" : "") + String($0.character) }.joined()
    }

    public mutating func add(_ stroke: Keystroke) -> Reading {
        if strokes.isEmpty, !stroke.isControl, let digit = stroke.character.wholeNumberValue, digit > 0 || count != nil {
            count = min((count ?? 0) * 10 + digit, 1_000_000)
            return .unfinished
        }

        strokes.append(stroke)
        let candidates = KeyBinding.all.filter { $0.strokes.starts(with: strokes) }

        if let exact = candidates.first(where: { $0.strokes.count == strokes.count }) {
            let command = exact.command.repeated(count)
            self = KeySequence()
            return .command(command)
        }
        if candidates.isEmpty {
            self = KeySequence()
            return .nothing
        }
        return .unfinished
    }
}

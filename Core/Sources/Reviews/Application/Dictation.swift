/// Whatever writes down what the person says.
public protocol Dictation: Sendable {
    /// Listens until `stop`, or until nobody reads the answers any more.
    ///
    /// - Parameters:
    ///   - language: As in `en-US`. Nil for the person's own.
    ///   - names: Names from the code that may come up.
    func listen(in language: String?, expecting names: [String]) -> AsyncThrowingStream<Heard, any Error>
    /// Stops listening. What was said last still comes, and then the stream ends.
    func stop() async
    /// The languages it understands.
    func languages() async -> [String]
}

public enum Heard: Hashable, Sendable {
    /// It has to fetch what it needs for this language first. From 0 to 1.
    case preparing(Double)
    /// It listens from now on.
    case started
    /// Everything said so far. The last words may still change.
    case words(String)
    /// How loud it is now, from 0 to 1.
    case loudness(Double)
}

public enum DictationProblem: Error, Hashable, Sendable {
    /// The person said no to the microphone.
    case notAllowed
    /// No microphone, or something else is using it.
    case noMicrophone
    /// Not on this device, or not in this language.
    case unavailable
}

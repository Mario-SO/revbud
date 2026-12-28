import Foundation
import Observation
import PullRequests
import Reviews
import SwiftUI

/// A comment while it is being said.
@Observable
final class Speech {
    enum State: Hashable {
        case idle
        /// Until the microphone is on, nobody should speak.
        case starting
        /// The first time in a language it has to be fetched.
        case preparing(Double)
        case listening(since: Date)
        case failed(DictationProblem)
    }

    static let language = "dictationLanguage"
    private static let quiet = Array(repeating: 0.0, count: 44)

    private(set) var state = State.idle
    /// Everything said so far, with names spelled as in the code.
    private(set) var words = ""
    /// How loud it was, the latest last.
    private(set) var loudness = quiet

    private let dictation: any Dictation
    @ObservationIgnored private var listening: Task<Void, Never>?

    init(_ dictation: any Dictation) { self.dictation = dictation }

    /// - Parameter written: What is there already. It goes on from that.
    func start(after written: String = "", expecting names: CodeNames) {
        listening?.cancel()
        state = .starting
        words = written
        loudness = Self.quiet
        let start = written.trimmingCharacters(in: .whitespacesAndNewlines)
        let language = UserDefaults.standard.string(forKey: Self.language)

        listening = Task {
            do {
                for try await heard in dictation.listen(in: language, expecting: names.all) {
                    guard !Task.isCancelled else { return }
                    switch heard {
                    case .preparing(let share): state = .preparing(share)
                    case .started: state = .listening(since: .now)
                    case .words(let text): words = [start, names.spelled(in: text)].filter { !$0.isEmpty }.joined(separator: " ")
                    case .loudness(let now): loudness = loudness.dropFirst() + [now]
                    }
                }
                if !Task.isCancelled { state = .idle }
            } catch {
                if !Task.isCancelled { state = .failed(error as? DictationProblem ?? .unavailable) }
            }
        }
    }

    /// Stops, and answers with everything that was said, the last words too.
    func finish() async -> String {
        await dictation.stop()
        // The last words take a moment. Nobody should wait for them long.
        let deadline = Task { [listening] in
            try await Task.sleep(for: .seconds(1.5))
            listening?.cancel()
        }
        await listening?.value
        deadline.cancel()
        state = .idle
        return words
    }

    func cancel() {
        listening?.cancel()
        listening = nil
        state = .idle
        words = ""
    }
}

extension DictationProblem {
    var explanation: String {
        switch self {
        case .notAllowed: "revbud may not use the microphone. You can allow it in Settings, or type instead."
        case .noMicrophone: "The microphone isn’t free. End the call or the recording that has it, or type instead."
        case .unavailable: "Dictation doesn’t work in this language here. Choose another in revbud’s settings, or type instead."
        }
    }
}

extension EnvironmentValues {
    @Entry var dictation: any Dictation = Deaf()
}

/// Hears nothing, for previews.
private struct Deaf: Dictation {
    func listen(in language: String?, expecting names: [String]) -> AsyncThrowingStream<Heard, any Error> {
        AsyncThrowingStream { $0.finish(throwing: DictationProblem.unavailable) }
    }
    func stop() async {}
    func languages() async -> [String] { [] }
}

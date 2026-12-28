import AVFAudio
import Foundation
import Reviews
import Speech

/// Apple's dictation, which runs on the device: what is said never leaves it.
public actor SpeechDictation: Dictation {
    private var session: Session?

    public init() {}

    public nonisolated func listen(in language: String?, expecting names: [String]) -> AsyncThrowingStream<Heard, any Error> {
        let (stream, answers) = AsyncThrowingStream.makeStream(of: Heard.self, throwing: (any Error).self)
        let work = Task {
            do {
                try await listen(in: language, expecting: names, telling: answers)
                answers.finish()
            } catch {
                answers.finish(throwing: error is DictationProblem ? error : DictationProblem.unavailable)
            }
        }
        answers.onTermination = { reason in
            guard case .cancelled = reason else { return }
            work.cancel()
            Task { await self.cancel() }
        }
        return stream
    }

    public func stop() async {
        guard let session else { return }
        session.microphone.stop()
        // Whatever was said last is still on its way through.
        try? await session.analyzer.finalizeAndFinishThroughEndOfInput()
    }

    public func languages() async -> [String] {
        await DictationTranscriber.supportedLocales.map { $0.identifier(.bcp47) }.sorted()
    }

    private func cancel() async {
        guard let session else { return }
        self.session = nil
        session.microphone.stop()
        await session.analyzer.cancelAndFinishNow()
    }

    private func listen(
        in language: String?, expecting names: [String], telling answers: AsyncThrowingStream<Heard, any Error>.Continuation
    ) async throws {
        await cancel()
        guard await AVAudioApplication.requestRecordPermission() else { throw DictationProblem.notAllowed }
        guard let locale = await Self.locale(for: language) else { throw DictationProblem.unavailable }

        let transcriber = DictationTranscriber(
            locale: locale, contentHints: [.shortForm], transcriptionOptions: [.punctuation],
            reportingOptions: [.volatileResults, .frequentFinalization], attributeOptions: []
        )
        try await Self.install(transcriber, telling: answers)
        try Task.checkCancellation()

        let context = AnalysisContext()
        // More than this and it starts hearing them everywhere.
        context.contextualStrings[.general] = Array(names.prefix(100))
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        try await analyzer.setContext(context)

        let converter = try await AnalyzerInputConverter.converter(compatibleWith: [transcriber])
        let (sound, soundIn) = AsyncStream.makeStream(of: AnalyzerInput.self)
        let microphone = Microphone()
        let session = Session(analyzer: analyzer, microphone: microphone)
        self.session = session
        defer {
            microphone.stop()
            if self.session === session { self.session = nil }
        }

        try microphone.start(converter: converter, sound: soundIn, answers: answers)
        answers.yield(.started)
        try await analyzer.start(inputSequence: sound)

        var settled = ""
        for try await result in transcriber.results {
            let words = String(result.text.characters)
            answers.yield(.words((settled + words).trimmingCharacters(in: .whitespacesAndNewlines)))
            if result.isFinal { settled += words }
        }
    }

    private static func locale(for language: String?) async -> Locale? {
        let wanted = language.map(Locale.init(identifier:)) ?? .current
        if let locale = await DictationTranscriber.supportedLocale(equivalentTo: wanted) { return locale }
        // Someone who chose a language should hear that it doesn't work.
        guard language == nil else { return nil }
        return await DictationTranscriber.supportedLocale(equivalentTo: Locale(identifier: "en-US"))
    }

    /// The first time in a language, the system has to download it.
    private static func install(
        _ transcriber: DictationTranscriber, telling answers: AsyncThrowingStream<Heard, any Error>.Continuation
    ) async throws {
        guard let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) else { return }
        answers.yield(.preparing(0))
        let progress = request.progress
        let watch = Task {
            while !Task.isCancelled {
                answers.yield(.preparing(progress.fractionCompleted))
                try await Task.sleep(for: .milliseconds(150))
            }
        }
        defer { watch.cancel() }
        try await request.downloadAndInstall()
    }
}

private final class Session: Sendable {
    let analyzer: SpeechAnalyzer
    let microphone: Microphone

    init(analyzer: SpeechAnalyzer, microphone: Microphone) {
        self.analyzer = analyzer
        self.microphone = microphone
    }
}

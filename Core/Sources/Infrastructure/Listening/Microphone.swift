import AVFAudio
import Reviews
import Speech
import Synchronization

/// The microphone while someone speaks. It lets go of it as soon as they stop.
final class Microphone: Sendable {
    /// `AVAudioEngine` may be used from any thread, one at a time.
    private struct Running: @unchecked Sendable {
        let engine: AVAudioEngine
        let converter: AnalyzerInputConverter
        let sound: AsyncStream<AnalyzerInput>.Continuation
    }

    private let running = Mutex<Running?>(nil)

    func start(
        converter: AnalyzerInputConverter, sound: AsyncStream<AnalyzerInput>.Continuation,
        answers: AsyncThrowingStream<Heard, any Error>.Continuation
    ) throws {
        #if os(iOS)
        let audio = AVAudioSession.sharedInstance()
        do {
            try audio.setCategory(.record, mode: .default, options: [.duckOthers])
            // Or nothing could be felt while lines are marked.
            try audio.setAllowHapticsAndSystemSoundsDuringRecording(true)
            try audio.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            throw DictationProblem.noMicrophone
        }
        #endif

        let engine = AVAudioEngine()
        let format = engine.inputNode.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw DictationProblem.noMicrophone }

        // Only the thread of the tap uses it until the tap is gone.
        nonisolated(unsafe) let tapped = converter
        do {
            try engine.inputNode.installAudioTap(onBus: 0, bufferSize: 2048, format: format) { buffer, _ in
                let sounds = AVAudioPCMBuffer(copying: buffer)
                answers.yield(.loudness(sounds.loudness))
                for input in (try? tapped.convert(sounds, at: nil)) ?? [] { sound.yield(input) }
            }
        } catch {
            throw DictationProblem.noMicrophone
        }
        engine.prepare()
        do { try engine.start() } catch {
            engine.inputNode.removeTap(onBus: 0)
            throw DictationProblem.noMicrophone
        }
        let now = Running(engine: engine, converter: converter, sound: sound)
        running.withLock { $0 = now }
    }

    func stop() {
        guard let last = running.withLock({ running in
            defer { running = nil }
            return running
        }) else { return }

        last.engine.inputNode.removeTap(onBus: 0)
        last.engine.stop()
        for input in (try? last.converter.flush()) ?? [] { last.sound.yield(input) }
        last.sound.finish()
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }
}

private extension AVAudioPCMBuffer {
    /// From 0, a quiet room, to 1, someone speaking up.
    var loudness: Double {
        guard let samples = floatChannelData?[0], frameLength > 0 else { return 0 }
        let sum = UnsafeBufferPointer(start: samples, count: Int(frameLength)).reduce(Float(0)) { $0 + $1 * $1 }
        let decibels = 10 * log10(max(Double(sum) / Double(frameLength), 1e-10))
        return min(max((decibels + 52) / 38, 0), 1)
    }
}

import Appearance
import DesignSystem
import Reviews
import SwiftUI

/// What revbud hears, as it is said. What it is about stays marked above.
struct SpeakingPanel: View {
    let session: ReadingSession

    @Environment(\.openURL) private var openURL

    private var speech: Speech { session.speech }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            DraftHeading(session: session) {
                if case .listening(let since) = speech.state {
                    Text(since, style: .timer).monospacedDigit().accessibilityHidden(true)
                }
            }
            heard
                .frame(maxWidth: .infinity, minHeight: 50, alignment: .topLeading)
            if isFailed {
                failedButtons
            } else {
                Waveform(loudness: speech.loudness).frame(height: 26).opacity(isListening ? 1 : 0.35)
                buttons
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 18)
        .padding(.bottom, 14)
    }

    private var isListening: Bool { if case .listening = speech.state { true } else { false } }
    private var isFailed: Bool { if case .failed = speech.state { true } else { false } }

    @ViewBuilder
    private var heard: some View {
        Group {
            switch speech.state {
            case .failed(let problem): Text(problem.explanation).font(.subheadline).foregroundStyle(.palette(\.text))
            case .preparing(let share):
                VStack(alignment: .leading, spacing: 8) {
                    Text("Getting dictation ready. This happens once.")
                    ProgressView(value: share)
                }
                .font(.subheadline)
                .foregroundStyle(.palette(\.secondaryText))
            case .starting where speech.words.isEmpty: hint("One moment…")
            case .listening where speech.words.isEmpty: hint("Say what should change")
            default:
                Text(speech.words)
                    .font(.title3)
                    .foregroundStyle(.palette(\.text))
                    .lineLimit(5)
                    .truncationMode(.head)
                    .contentTransition(.opacity)
                    .animation(.easeOut(duration: 0.15), value: speech.words)
            }
        }
        .padding(.horizontal, 6)
    }

    private func hint(_ words: LocalizedStringKey) -> some View {
        Text(words).font(.title3).foregroundStyle(.palette(\.secondaryText))
    }

    private var buttons: some View {
        HStack(spacing: 8) {
            Button("Cancel") { session.cancel() }.buttonStyle(.quiet)
            Button("Type", systemImage: "keyboard") { session.write() }.buttonStyle(.quiet)
            Spacer(minLength: 0)
            Button("Keep", systemImage: "checkmark") { session.keepSpoken() }
                .buttonStyle(.mainAction)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .fixedSize()
        }
    }

    private var failedButtons: some View {
        HStack(spacing: 8) {
            Button("Cancel") { session.cancel() }.buttonStyle(.quiet)
            if speech.state == .failed(.notAllowed) {
                Button("Open Settings") { URL(string: UIApplication.openSettingsURLString).map { openURL($0) } }.buttonStyle(.quiet)
            }
            Spacer(minLength: 0)
            Button("Type", systemImage: "keyboard") { session.write() }
                .buttonStyle(.mainAction)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .fixedSize()
        }
    }
}

/// The number a comment will have, and the lines it is about.
struct DraftHeading<End: View>: View {
    let session: ReadingSession
    @ViewBuilder let end: End

    var body: some View {
        HStack(spacing: 8) {
            if let draft = session.markup.draft {
                CommentNumber(draft.number, isDraft: true)
                Text(place(of: draft.subject)).lineLimit(1).truncationMode(.middle)
            }
            Spacer(minLength: 0)
            end
        }
        .font(.footnote)
        .foregroundStyle(.palette(\.secondaryText))
        .padding(.horizontal, 6)
        .frame(minHeight: 20)
    }

    private func place(of subject: Comment.Subject) -> String {
        guard let name = subject.path?.split(separator: "/").last else { return subject.label }
        return "\(name), \(subject.label.prefix(1).lowercased() + subject.label.dropFirst())"
    }
}

/// How loud it was over the last moments.
struct Waveform: View {
    let loudness: [Double]

    @Environment(\.palette) private var palette

    var body: some View {
        Canvas { [palette, loudness] context, size in
            let pitch = size.width / CGFloat(loudness.count)
            for (index, level) in loudness.enumerated() {
                let height = max(3, level * size.height)
                let bar = CGRect(x: CGFloat(index) * pitch + (pitch - 3) / 2, y: (size.height - height) / 2, width: 3, height: height)
                context.fill(Path(roundedRect: bar, cornerRadius: 1.5), with: .color(Color(palette.pen)))
            }
        }
        .padding(.horizontal, 6)
        .accessibilityHidden(true)
    }
}

import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// The app itself, on a pull request with one mistake. A card says what to do next, and knows when
/// it was done.
struct PracticePage: View {
    let goOn: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var practice = Practice()
    @State private var cardHeight: CGFloat = 96

    private enum Step: Int, CaseIterable {
        case marking, commenting, pulling, over
    }

    /// The first one that isn't done. Whoever goes ahead is never held back.
    private var step: Step {
        if !practice.done.contains(.commented) { return practice.done.contains(.marked) ? .commenting : .marking }
        return practice.done.contains(.pulledUp) ? .over : .pulling
    }

    var body: some View {
        ZStack(alignment: .top) {
            if let review = practice.desk.review {
                ReadingScreen(review: review, leave: {}, practice: practice, topRoom: cardHeight + 14)
                    .environment(practice.desk)
            }
            card
                .padding(.horizontal, 12)
                .padding(.top, 6)
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { cardHeight = $0 }
        }
        .task { await practice.prepare() }
        .sensoryFeedback(.success, trigger: step) { $1.rawValue > $0.rawValue }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.headline)
                    Text(words).font(.subheadline).foregroundStyle(.palette(\.secondaryText)).fixedSize(horizontal: false, vertical: true)
                }
                .id(step)
                .transition(reducesMotion ? AnyTransition.opacity : AnyTransition(.blurReplace))
                Spacer(minLength: 0)
                if step != .over {
                    Button(action: goOn) { Text("Skip").font(.subheadline.weight(.medium)).frame(minWidth: 44, minHeight: 32).contentShape(.rect) }
                        .buttonStyle(.pressed)
                }
            }
            if step == .over {
                TourButton(title: "Continue", action: goOn).transition(.opacity)
            } else {
                progress
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .glassEffect(.regular, in: .rect(cornerRadius: 28, style: .continuous))
        .animation(.spring(duration: 0.35, bounce: 0), value: step)
    }

    private var progress: some View {
        HStack(spacing: 5) {
            ForEach(Step.allCases.dropLast(), id: \.self) { one in
                Capsule()
                    .fill(.palette(\.text).opacity(one.rawValue < step.rawValue ? 0.85 : one == step ? 0.4 : 0.14))
                    .frame(height: 4)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Step \(step.rawValue + 1) of 3")
    }

    private var title: LocalizedStringKey {
        switch step {
        case .marking: "Tap the loop on line 9"
        case .commenting: "Say what should change"
        case .pulling: "Pull the bar up"
        case .over: "That’s all of it"
        }
    }

    private var words: LocalizedStringKey {
        switch step {
        case .marking: "It never gives up. One tap marks the whole statement. Hold and slide to choose lines yourself."
        case .commenting: "Tap the microphone and say it the way you would to the author. Or tap Type."
        case .pulling: "First comes the outline of the file, and further up the map of every file. Scroll the code, and it’s gone."
        case .over: "Comments go to GitHub, or to your coding agent as one prompt. Nothing leaves before you say so."
        }
    }
}

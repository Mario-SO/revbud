import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// Says what revbud is for, above a review that does itself.
struct WelcomePage: View {
    let goOn: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var practice = Practice()

    var body: some View {
        VStack(spacing: 0) {
            Image(.face)
                .resizable()
                .frame(width: 76, height: 76)
                .accessibilityHidden(true)
                .arrives(0)
            Text("Review code out loud")
                .font(.system(size: 34, weight: .bold))
                .tracking(-0.6)
                .multilineTextAlignment(.center)
                .padding(.top, 14)
                .accessibilityAddTraits(.isHeader)
                .arrives(1)
            Text("Read a pull request with your thumb, and say what should change.")
                .font(.body)
                .foregroundStyle(.palette(\.secondaryText))
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)
                .padding(.top, 8)
                .arrives(2)

            demo.padding(.top, 24).padding(.bottom, 20).arrives(3)

            TourButton(title: "Try it", action: goOn).arrives(4)
        }
        .padding(.horizontal, 24)
        .padding(.top, 20)
        .padding(.bottom, 12)
        .task { await practice.play(atOnce: reducesMotion) }
    }

    private var demo: some View {
        let shape = RoundedRectangle(cornerRadius: 34, style: .continuous)

        return ZStack {
            Rectangle().fill(.palette(\.background))
            if let review = practice.desk.review {
                ReadingScreen(review: review, leave: {}, practice: practice)
                    .environment(practice.desk)
                    .environment(\.dictation, RehearsedDictation())
                    .transition(.opacity)
            }
        }
        .clipShape(shape)
        .overlay { shape.strokeBorder(.palette(\.text).opacity(0.12)) }
        // Only to look at.
        .allowsHitTesting(false)
        .accessibilityElement()
        .accessibilityLabel("A review: a loop is marked, and a comment about it is spoken")
    }
}

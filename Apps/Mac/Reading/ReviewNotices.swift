import DesignSystem
import Reviews
import SwiftUI

/// Things the reviewer must know before trusting what is on screen.
struct ReviewNotices: View {
    let review: Review

    @Environment(ReviewDesk.self) private var desk
    @Environment(ReadingSession.self) private var session
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        VStack(spacing: 6) {
            if let warning = review.pullRequest.warningAboutMissingFiles { notice(warning) }
            if let problem = desk.problem {
                notice(problem.reason.explanation) {
                    QuietButton("Close", systemImage: "xmark") { desk.dismissProblem() }
                }
            }
            if let news = session.news { notice(news) }
            if desk.hasUnsavedChanges { notice("Your last change could not be saved to disk.") }

            if let secondPass = desk.secondPass {
                notice(secondPass.announcement) {
                    Button("Review new version") { session.moveOn() }
                }
            }
        }
        .animation(.smooth(duration: 0.25), value: desk.problem)
        .animation(.smooth(duration: 0.25), value: desk.secondPass)
    }

    private func notice(_ text: String, @ViewBuilder action: () -> some View = EmptyView.init) -> some View {
        HStack(spacing: 14) {
            Text(text)
                .foregroundStyle(.palette(\.text))
                .fixedSize(horizontal: false, vertical: true)
            action()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.palette(\.raised), in: .rect(cornerRadius: 12))
        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(.palette(\.text).opacity(0.1)) }
        .shadow(color: .black.opacity(0.2), radius: 8, y: 2)
        .frame(maxWidth: 560)
        .transition(reducesMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
    }
}

import DesignSystem
import Reviews
import SwiftUI

/// Things the reviewer must know before trusting what is on screen.
struct ReviewNotices: View {
    let review: Review

    @Environment(ReviewDesk.self) private var desk
    @Environment(\.headerInset) private var headerInset

    var body: some View {
        VStack(spacing: 0) {
            if let warning = review.pullRequest.warningAboutMissingFiles { notice(warning) }
            if let problem = desk.problem { notice(problem.reason.explanation) }
            if desk.hasUnsavedChanges { notice("Your last change could not be saved to disk.") }

            if let secondPass = desk.secondPass {
                notice(secondPass.announcement) {
                    Button("Review new version") { desk.moveOn() }
                }
            }
        }
    }

    private func notice(_ text: String, @ViewBuilder action: () -> some View = EmptyView.init) -> some View {
        HStack {
            Text(text).foregroundStyle(.palette(\.text))
            Spacer()
            action()
        }
        .padding(.leading, max(14, headerInset))
        .padding(.trailing, 14)
        .padding(.vertical, 8)
        .background(.palette(\.raised))
        .overlay(alignment: .bottom) { Divider() }
    }
}

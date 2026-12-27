import Accounts
import DesignSystem
import Reviews
import SwiftUI

/// Shows the review on the desk, or a place to open one.
struct RootView: View {
    @Environment(ReviewDesk.self) private var desk
    @Environment(Account.self) private var account

    var body: some View {
        Group {
            if let review = desk.review {
                ReviewView(review: review, desk: desk).id(review.id)
            } else {
                OpeningView()
            }
        }
        .background(.palette(\.surface))
        .hidesTitleBar()
        .task { await desk.resume() }
        .task(id: desk.problem) { await account.resume() }
        .onChange(of: account.status) { openAfterConnecting() }
    }

    /// Tries again what could not be opened before, now that revbud may be allowed to see it.
    private func openAfterConnecting() {
        guard case .signedIn = account.status, let problem = desk.problem, problem.reason.isAboutAccess else { return }
        Task { await desk.open(problem.link) }
    }
}

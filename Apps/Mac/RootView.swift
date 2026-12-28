import Accounts
import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// Shows the review on the desk, or a place to open one.
struct RootView: View {
    @Environment(ReviewDesk.self) private var desk
    @Environment(Account.self) private var account
    @Environment(Inbox.self) private var inbox
    @Environment(Quitting.self) private var quitting
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @AppStorage(OpeningPreference.showsWaitingList) private var showsWaitingList = true
    @AppStorage(TourPreference.isOver) private var isTourOver = false
    /// When GitHub was asked for the list that is there now.
    @State private var askedAt = Date.distantPast

    var body: some View {
        Group {
            if !isTourOver {
                TourView { isTourOver = true }
            } else if let review = desk.review {
                ReviewView(review: review, desk: desk).id(review.id)
            } else {
                OpeningView()
            }
        }
        .transition(.opacity)
        .animation(reducesMotion ? nil : .easeOut(duration: 0.3), value: isTourOver)
        .background(.palette(\.surface))
        .hidesTitleBar()
        .task { await desk.resume() }
        .task(id: desk.problem) { await account.resume() }
        .onChange(of: account.status) { openAfterConnecting() }
        .task(id: waitingFor) { await askWhatWaits() }
        .onOpenURL(perform: open)
    }

    /// Asks again whenever the list comes into view, or the app does while it is.
    private var waitingFor: [AnyHashable?] { [account.connection, showsWaitingList, desk.review == nil, phase == .active] }

    private func askWhatWaits() async {
        guard showsWaitingList, account.connection != nil else { return inbox.clear() }
        if inbox.list != nil {
            // Nobody reads it now, or it is only seconds old.
            guard desk.review == nil, phase == .active else { return }
            guard inbox.problem != nil || askedAt.timeIntervalSinceNow < -10 else { return }
        }
        let now = Date.now
        await inbox.ask()
        if inbox.problem == nil { askedAt = now }
    }

    /// Opens what the `revbud` command asked for.
    private func open(_ url: URL) {
        guard let link = OpeningLink(url) else { return }
        isTourOver = true
        if let folder = link.folder { EditorPreference.checkouts[link.pullRequest.repositoryName] = folder }

        let open = { [desk] in
            guard desk.review?.id != link.pullRequest else { return }
            Task { await desk.open(link.pullRequest) }
        }
        if desk.review != nil, let session = quitting.session { session.leaveDraft(then: open) } else { open() }
    }

    /// Tries again what could not be opened before, now that revbud may be allowed to see it.
    private func openAfterConnecting() {
        guard case .signedIn = account.status, let problem = desk.problem, problem.reason.isAboutAccess else { return }
        Task { await desk.open(problem.link) }
    }
}

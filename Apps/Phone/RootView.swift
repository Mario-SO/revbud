import Accounts
import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// The tour the first time, and then the pull requests to open and the one that is.
struct RootView: View {
    @Environment(ReviewDesk.self) private var desk
    @Environment(Account.self) private var account
    @Environment(Inbox.self) private var inbox
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @AppStorage(TourPreference.isOver) private var isTourOver = false

    var body: some View {
        ZStack {
            Rectangle().fill(.palette(\.surface)).ignoresSafeArea()
            if isTourOver {
                home.transition(.opacity)
            } else {
                TourView(finish: endTour).transition(reducesMotion ? AnyTransition.opacity : .opacity.combined(with: .scale(scale: 0.97)))
            }
        }
        .animation(.easeOut(duration: 0.3), value: isTourOver)
        .task {
            await account.resume()
            // Nothing should open behind the tour.
            if isTourOver { await desk.resume() }
        }
        .task(id: account.connection) { if account.connection == nil { inbox.clear() } else { await inbox.ask() } }
        .onChange(of: phase) {
            guard phase == .active else { return }
            Task {
                await account.resume()
                if account.connection != nil { await inbox.ask() }
            }
        }
        .onOpenURL { url in
            guard let link = OpeningLink(url)?.pullRequest ?? PullRequestLink(url.absoluteString) else { return }
            isTourOver = true
            Task { await desk.open(link) }
        }
    }

    /// Whatever was read before the tour belongs in the list after it.
    private func endTour() {
        isTourOver = true
        Task { await desk.readLibrary() }
    }

    private var home: some View {
        NavigationStack(path: path) {
            OpeningScreen()
                .navigationDestination(for: PullRequestLink.self) { _ in
                    if let review = desk.review { ReadingScreen(review: review, leave: desk.close) }
                }
        }
    }

    /// The desk knows what is open, so there is nothing more to keep.
    private var path: Binding<[PullRequestLink]> {
        Binding { desk.review.map { [$0.id] } ?? [] } set: { if $0.isEmpty { desk.close() } }
    }
}

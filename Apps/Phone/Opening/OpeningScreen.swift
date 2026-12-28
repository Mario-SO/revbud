import Accounts
import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// What waits for the person, what they read last, and a place for a link where the thumb is.
struct OpeningScreen: View {
    @Environment(ReviewDesk.self) private var desk
    @Environment(Account.self) private var account
    @Environment(Inbox.self) private var inbox
    @AppStorage(OpeningPreference.showsWaitingList) private var showsWaitingList = true
    @State private var isInSettings = false

    var body: some View {
        List {
            Group {
                if desk.problem != nil { Section { OpeningProblem() } }
                waiting
                if !recent.isEmpty {
                    Section("Recent") { ForEach(recent) { RecentRow(review: $0) } }
                }
                if account.isKnown, account.connection == nil, desk.problem?.reason.isAboutAccess != true {
                    Section {
                        GitHubConnection()
                    } header: {
                        Text("Your own pull requests")
                    } footer: {
                        Text("Public ones need no account: paste a link below.")
                    }
                }
            }
            .raisedRows()
        }
        .onSurface()
        .navigationTitle("Pull requests")
        .toolbar {
            Button("Settings", systemImage: "gearshape") { isInSettings = true }
        }
        .refreshable { if account.connection != nil { await inbox.ask() } }
        .safeAreaBar(edge: .bottom) { LinkField().padding(.horizontal, 16).padding(.bottom, 8) }
        .scrollDismissesKeyboard(.interactively)
        .sheet(isPresented: $isInSettings) { SettingsScreen() }
    }

    @ViewBuilder
    private var waiting: some View {
        if showsWaitingList, account.connection != nil {
            if let list = inbox.list {
                if !list.toReview.isEmpty {
                    Section("Waiting for you") { ForEach(list.toReview) { WaitingRow(waiting: $0, showsAuthor: true) } }
                }
                if !list.opened.isEmpty {
                    Section("Yours") { ForEach(list.opened) { WaitingRow(waiting: $0, showsAuthor: false) } }
                }
                if list.isEmpty, recent.isEmpty {
                    Section { Text("Nothing waits for you. Paste a link to open any pull request.").foregroundStyle(.palette(\.secondaryText)) }
                }
            } else if let problem = inbox.problem {
                Section { Text(problem.explanation).font(.subheadline).foregroundStyle(.palette(\.removed)) }
            } else if inbox.isAsking {
                Section { ProgressView().frame(maxWidth: .infinity) }
            }
        }
    }

    /// Without those that are listed above already.
    private var recent: [RecentReview] {
        guard showsWaitingList, let list = inbox.list else { return desk.recentReviews }
        let above = Set((list.toReview + list.opened).map(\.link))
        return desk.recentReviews.filter { !above.contains($0.id) }
    }
}

enum OpeningPreference {
    static let showsWaitingList = "showsWaitingList"
}

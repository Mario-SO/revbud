import Accounts
import DesignSystem
import GitHub
import Highlighting
import PullRequests
import Reviews
import Storage
import SwiftUI

/// The Mac app: a window for reading with a keyboard and a pointer.
@main
struct RevbudApp: App {
    @State private var desk: ReviewDesk
    @State private var account: Account
    @State private var inbox: Inbox
    @State private var highlighter = HighlightJS()
    @State private var updater = Updater()

    @NSApplicationDelegateAdaptor private var quitting: Quitting

    init() {
        EarlierVersion.bringAlong()
        let gitHub = GitHubAccount()
        let desk = ReviewDesk(
            source: GitHubPullRequestSource(account: gitHub),
            library: FileReviewLibrary(folder: .ownSupport.appending(path: "Reviews")),
            poster: GitHubReviewPoster(account: gitHub)
        )
        self.desk = desk
        account = Account(signIn: gitHub)
        inbox = Inbox(source: GitHubWaitingList(account: gitHub))
        quitting.desk = desk
    }

    var body: some Scene {
        Window("revbud", id: "review") {
            RootView()
                .environment(desk)
                .environment(quitting)
                .environment(account)
                .environment(inbox)
                .environment(updater)
                .environment(\.syntaxHighlighter, highlighter)
                .usesPreferredPalette()
                .usesPreferredCodeStyle()
                .frame(minWidth: 760, minHeight: 480)
        }
        .defaultSize(width: 1180, height: 800)
        .commands { ReviewCommands(desk: desk, updater: updater) }

        Settings {
            SettingsView()
                .environment(quitting)
                .environment(account)
                .environment(updater)
                .environment(\.syntaxHighlighter, highlighter)
                .usesPreferredPalette()
                .usesPreferredCodeStyle()
        }
    }
}

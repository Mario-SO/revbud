import Accounts
import DesignSystem
import GitHub
import Highlighting
import Reviews
import Storage
import SwiftUI

/// The Mac app: a window for reading with a keyboard and a pointer.
@main
struct RevbudApp: App {
    @State private var desk: ReviewDesk
    @State private var account: Account
    @State private var highlighter = HighlightJS()

    @NSApplicationDelegateAdaptor private var quitting: Quitting

    init() {
        let gitHub = GitHubAccount()
        let desk = ReviewDesk(source: GitHubPullRequestSource(account: gitHub), library: FileReviewLibrary())
        self.desk = desk
        account = Account(signIn: gitHub)
        quitting.desk = desk
    }

    var body: some Scene {
        Window("revbud", id: "review") {
            RootView()
                .environment(desk)
                .environment(quitting)
                .environment(account)
                .environment(\.syntaxHighlighter, highlighter)
                .usesPreferredPalette()
                .usesPreferredCodeStyle()
                .frame(minWidth: 760, minHeight: 480)
        }
        .defaultSize(width: 1180, height: 800)
        .commands { ReviewCommands(desk: desk) }

        Settings {
            SettingsView()
                .environment(account)
                .environment(\.syntaxHighlighter, highlighter)
                .usesPreferredPalette()
                .usesPreferredCodeStyle()
        }
    }
}

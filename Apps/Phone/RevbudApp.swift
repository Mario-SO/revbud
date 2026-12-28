import Accounts
import DesignSystem
import GitHub
import Highlighting
import Listening
import PullRequests
import Reviews
import Storage
import SwiftUI

/// The iPhone app: the code has the screen, and one bar under the thumb does the rest.
@main
struct RevbudApp: App {
    @State private var desk: ReviewDesk
    @State private var account: Account
    @State private var inbox: Inbox
    @State private var highlighter = HighlightJS()
    private let dictation = SpeechDictation()

    init() {
        let gitHub = GitHubAccount()
        desk = ReviewDesk(
            source: GitHubPullRequestSource(account: gitHub), library: FileReviewLibrary(), poster: GitHubReviewPoster(account: gitHub)
        )
        account = Account(signIn: gitHub)
        inbox = Inbox(source: GitHubWaitingList(account: gitHub))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(desk)
                .environment(account)
                .environment(inbox)
                .environment(\.syntaxHighlighter, highlighter)
                .environment(\.dictation, dictation)
                .usesPreferredPalette()
                .usesPreferredCodeStyle()
        }
    }
}

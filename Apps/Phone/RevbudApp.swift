import DesignSystem
import GitHub
import Highlighting
import Reviews
import Storage
import SwiftUI

/// The iPhone app: one thing per screen, everything within reach of a thumb.
@main
struct RevbudApp: App {
    @State private var desk = ReviewDesk(source: GitHubPullRequestSource(), library: FileReviewLibrary())
    @State private var highlighter = HighlightJS()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(desk)
                .environment(\.syntaxHighlighter, highlighter)
                .usesPreferredPalette()
        }
    }
}

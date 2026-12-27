import DesignSystem
import GitHub
import Highlighting
import Reviews
import Storage
import SwiftUI

/// The iPad app: a sheet of paper to mark up, with room beside it for notes.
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

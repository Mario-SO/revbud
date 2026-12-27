import DesignSystem
import GitHub
import Reviews
import Storage
import SwiftUI

/// The iPad app: a sheet of paper to mark up, with room beside it for notes.
@main
struct RevbudApp: App {
    @State private var desk = ReviewDesk(source: GitHubPullRequestSource(), library: FileReviewLibrary())

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(desk)
                .usesPreferredPalette()
        }
    }
}

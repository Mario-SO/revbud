import DesignSystem
import GitHub
import Reviews
import Storage
import SwiftUI

/// The iPhone app: one thing per screen, everything within reach of a thumb.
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

import DesignSystem
import GitHub
import Reviews
import Storage
import SwiftUI

/// The Mac app: a window for reading with a keyboard and a pointer.
@main
struct RevbudApp: App {
    @State private var desk = ReviewDesk(source: GitHubPullRequestSource(), library: FileReviewLibrary())

    var body: some Scene {
        Window("revbud", id: "review") {
            RootView()
                .environment(desk)
                .usesPreferredPalette()
                .frame(minWidth: 760, minHeight: 480)
        }
        .defaultSize(width: 1180, height: 800)
        .commands { ReviewCommands(desk: desk) }

        Settings {
            SettingsView()
        }
    }
}

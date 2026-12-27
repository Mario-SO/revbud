import Prompts
import Reviews
import SwiftUI

struct ReviewCommands: Commands {
    let desk: ReviewDesk

    @AppStorage(SidebarPreference.isShown) private var isSidebarShown = true

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Open Pull Request…") { desk.close() }
                .keyboardShortcut("o")
        }

        CommandGroup(replacing: .sidebar) {
            Button(isSidebarShown ? "Hide Sidebar" : "Show Sidebar") { isSidebarShown.toggle() }
                .keyboardShortcut("s", modifiers: [.command, .control])
        }

        CommandMenu("Review") {
            Button("Copy Prompt") {
                desk.review.flatMap { FixPrompt(for: $0) }?.copy()
            }
            .keyboardShortcut("c", modifiers: [.command, .shift])
            .disabled(desk.review?.comments.isEmpty ?? true)

            Button("Check for New Commits") {
                Task { await desk.lookAgain() }
            }
            .keyboardShortcut("r")
            .disabled(desk.review == nil || desk.activity != .idle)
        }
    }
}

import DesignSystem
import Reviews
import SwiftUI

/// Copies, then says so in place.
struct CopyPromptButton: View {
    let review: Review

    @Environment(ReadingSession.self) private var session

    var body: some View {
        Button {
            session.perform(.copyPrompt)
        } label: {
            HStack {
                // Both labels take up room, so confirming never changes the button's width.
                ZStack {
                    Text("Copy prompt").opacity(isCopied ? 0 : 1)
                    Text("Prompt copied").opacity(isCopied ? 1 : 0)
                }
                ShortcutHint("⇧⌘C")
            }
        }
        .buttonStyle(.mainAction)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .accessibilityLabel(isCopied ? "Prompt copied" : "Copy prompt")
    }

    /// A new or a changed comment needs a new prompt.
    private var isCopied: Bool { session.copied == review.comments }
}

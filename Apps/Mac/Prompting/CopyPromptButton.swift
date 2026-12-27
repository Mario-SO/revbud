import AppKit
import DesignSystem
import Prompts
import SwiftUI

/// Copies, then says so in place.
struct CopyPromptButton: View {
    let prompt: FixPrompt

    @State private var copied: FixPrompt?

    var body: some View {
        Button {
            prompt.copy()
            copied = prompt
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
        // The menu has the same shortcut, but only the button can say that it worked.
        .keyboardShortcut("c", modifiers: [.command, .shift])
        .accessibilityLabel(isCopied ? "Prompt copied" : "Copy prompt")
        .task(id: copied) {
            try? await Task.sleep(for: .seconds(2))
            copied = nil
        }
    }

    private var isCopied: Bool { copied == prompt }
}

extension FixPrompt {
    func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}

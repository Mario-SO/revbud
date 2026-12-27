import DesignSystem
import Prompts
import Reviews
import SwiftUI

/// Copy, share, or drag the prompt into an agent open beside this window.
struct PromptBar: View {
    let review: Review

    @State private var copied: FixPrompt?

    var body: some View {
        if let prompt = FixPrompt(for: review) {
            GlassEffectContainer {
                HStack {
                    Button { copy(prompt) } label: {
                        Text(copied == prompt ? "Prompt copied" : "Copy prompt")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.mainAction)
                    .buttonBorderShape(.capsule)
                    .keyboardShortcut("c", modifiers: [.command, .shift])
                    .draggable(prompt.text)

                    ShareLink(item: prompt.text) { Label("Share prompt", systemImage: "square.and.arrow.up") }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.glass)
                }
            }
            .controlSize(.large)
            .padding()
        }
    }

    private func copy(_ prompt: FixPrompt) {
        UIPasteboard.general.string = prompt.text
        copied = prompt
        Task {
            try? await Task.sleep(for: .seconds(2))
            copied = nil
        }
    }
}

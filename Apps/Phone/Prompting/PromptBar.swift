import DesignSystem
import Prompts
import Reviews
import SwiftUI

/// Copy for pasting on another device, or share straight to an agent on this one.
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

                    ShareLink(item: prompt.text) { Label("Share prompt", systemImage: "square.and.arrow.up") }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.glass)
                }
            }
            .controlSize(.large)
            .padding(.horizontal)
            .sensoryFeedback(.success, trigger: copied) { $1 != nil }
        } else {
            Text("Open a file and tap a line to comment")
                .font(.subheadline)
                .foregroundStyle(.secondary)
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

import DesignSystem
import Prompts
import SwiftUI

/// Exactly the text that will leave the app.
struct PromptPreview: View {
    let prompt: FixPrompt

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                Text(prompt.text)
                    .font(.callout.monospaced())
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .slimScrollBar()
            }
            Divider()
            Text("About \(prompt.approximateTokenCount) tokens")
                .foregroundStyle(.secondary)
                .padding(12)
        }
        .frame(width: 600, height: 460)
    }
}

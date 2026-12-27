import DesignSystem
import SwiftUI

/// Says what revbud is for, above a review that writes itself.
struct WelcomePage: View {
    /// The code starts below this.
    static let height: CGFloat = 388

    let start: () -> Void
    let skip: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 92, height: 92)
                .accessibilityHidden(true)
                .arrives(0)
            Text("Welcome to revbud")
                .font(.system(size: 38, weight: .bold))
                .tracking(-0.7)
                .padding(.top, 10)
                .accessibilityAddTraits(.isHeader)
                .arrives(1)
            Text("Read a pull request, say what should change, and hand it all to your coding agent or to GitHub.")
                .font(.system(size: 16))
                .lineSpacing(3)
                .multilineTextAlignment(.center)
                .foregroundStyle(.palette(\.secondaryText))
                .frame(maxWidth: 440)
                .padding(.top, 10)
                .arrives(2)
            HStack(spacing: 18) {
                // Or it has the keyboard at first, and Space would skip.
                Button("Skip tour", action: skip).buttonStyle(.borderless).focusable(false)
                Button(action: start) {
                    HStack {
                        Text("Take the tour")
                        ShortcutHint("↩")
                    }
                }
                .buttonStyle(.mainAction)
                .buttonBorderShape(.capsule)
                .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
            .padding(.top, 24)
            .arrives(3)
        }
        .padding(.top, 44)
    }
}

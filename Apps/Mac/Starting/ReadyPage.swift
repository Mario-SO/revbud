import Accounts
import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// The keys once more, and the way to the first pull request.
struct ReadyPage: View {
    let goBack: () -> Void
    let finish: () -> Void

    @Environment(Account.self) private var account
    @Environment(Inbox.self) private var inbox
    @Environment(ReviewDesk.self) private var desk

    private static let keys: [(title: LocalizedStringKey, keys: [String])] = [
        ("Line by line", ["j", "k"]),
        ("Change a comment", ["e"]),
        ("Change by change", ["]c", "[c"]),
        ("Mark a file as viewed", ["m"]),
        ("File by file", ["]f", "[f"]),
        ("Copy the prompt", [WindowCommand.copyPrompt.shortcut.text]),
        ("Mark lines", ["⇧J", "⇧K"]),
        ("Post to GitHub", [WindowCommand.postReview.shortcut.text]),
        ("Comment", ["c"]),
        ("Open another pull request", [WindowCommand.openPullRequest.shortcut.text]),
    ]

    var body: some View {
        VStack(spacing: 0) {
            Text("You’re ready")
                .font(.system(size: 38, weight: .bold))
                .tracking(-0.7)
                .accessibilityAddTraits(.isHeader)
                .arrives(0)
            Text(nextStep)
                .font(.system(size: 16))
                .lineSpacing(3)
                .multilineTextAlignment(.center)
                .foregroundStyle(.palette(\.secondaryText))
                .frame(maxWidth: 460)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
                .arrives(1)

            recap
                .padding(.top, 34)
                .arrives(2)

            HStack(spacing: 6) {
                Text("Forgot one? Press")
                KeyCaps("?")
                Text("in a review for all of them, or")
                KeyCaps(WindowCommand.showCommands.shortcut.text)
                Text("to find a command by name.")
            }
            .font(.system(size: 13))
            .foregroundStyle(.palette(\.secondaryText))
            .padding(.top, 20)
            .arrives(3)

            HStack(spacing: 18) {
                Button("Back", action: goBack).buttonStyle(.borderless).keyboardShortcut("[").focusable(false)
                Button(action: finish) {
                    HStack {
                        Text(desk.review == nil ? "Open a pull request" : "Go to your review")
                        ShortcutHint("↩")
                    }
                }
                .buttonStyle(.mainAction)
                .buttonBorderShape(.capsule)
                .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
            .padding(.top, 34)
            .arrives(4)
        }
        .padding(40)
    }

    private var nextStep: LocalizedStringKey {
        if desk.review != nil { return "Your review is where you left it." }
        if let count = inbox.list?.toReview.count, count > 0 {
            return "^[\(count) pull request](inflect: true) waiting for your review. Pick one from the list, or paste a link."
        }
        return account.connection == nil
            ? "Copy the link of any public pull request and paste it on the next page."
            : "Copy the link of a pull request and paste it on the next page. Those waiting for you will be listed there."
    }

    private var recap: some View {
        LazyVGrid(columns: Array(repeating: GridItem(spacing: 44), count: 2), spacing: 0) {
            ForEach(Self.keys.indices, id: \.self) { index in
                HStack(spacing: 8) {
                    Text(Self.keys[index].title).font(.system(size: 14))
                    Spacer(minLength: 12)
                    ForEach(Self.keys[index].keys, id: \.self) { KeyCaps($0) }
                }
                .frame(height: 38)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 10)
        .frame(maxWidth: 640)
        .background(.palette(\.raised), in: .rect(cornerRadius: 14, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.palette(\.text).opacity(0.08)) }
    }
}

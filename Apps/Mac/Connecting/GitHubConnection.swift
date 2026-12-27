import Accounts
import DesignSystem
import SwiftUI

/// Connects revbud to GitHub, or says who is connected. It is the same in Settings and under
/// a pull request that would not open.
struct GitHubConnection: View {
    /// Whose repositories a new token should read, when that is known.
    var owner: String?

    @Environment(Account.self) private var account
    @Environment(\.openURL) private var openURL
    @State private var isUsingToken = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch account.status {
            case .signedOut:
                if isUsingToken || !account.offersCode {
                    TokenEntry(owner: owner)
                } else {
                    HStack {
                        Button("Connect GitHub…") { account.connect() }
                        Button("Use a token…") { isUsingToken = true }
                    }
                }
                if let problem = account.problem {
                    Text(problem.explanation).foregroundStyle(.palette(\.removed))
                }
            case .starting:
                ProgressView().controlSize(.small)
            case .waiting(let code):
                CodeEntry(code: code)
            case .signedIn(let connection):
                Text("Connected as \(connection.name)")
                HStack {
                    Button("Change access on GitHub…") { openURL(connection.accessPage) }
                    Button("Disconnect") { Task { await account.disconnect() } }
                }
            }
        }
    }
}

/// The code to type on GitHub, while revbud waits for it.
private struct CodeEntry: View {
    let code: SignInCode

    @Environment(Account.self) private var account
    @Environment(\.openURL) private var openURL

    var body: some View {
        Text("Enter this code on GitHub to connect.")
        Text(code.text)
            .font(.title.monospaced().bold())
            .textSelection(.enabled)
            .accessibilityLabel(code.text.map(String.init).joined(separator: " "))
        HStack {
            Button("Copy code and open GitHub") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(code.text, forType: .string)
                openURL(code.page)
            }
            Button("Cancel") { account.cancel() }
            ProgressView().controlSize(.small)
        }
    }
}

/// A token the person made on GitHub, for when they can't connect with a code.
private struct TokenEntry: View {
    let owner: String?

    @Environment(Account.self) private var account
    @Environment(\.openURL) private var openURL
    @State private var token = ""

    var body: some View {
        HStack {
            SecureField("GitHub token", text: $token, prompt: Text("Paste a GitHub token"))
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .onSubmit(connect)
            Button("Connect", action: connect).disabled(token.isEmpty)
        }
        Button("Make a read-only token on GitHub…") { openURL(account.tokenPage(for: owner)) }
    }

    private func connect() {
        guard !token.isEmpty else { return }
        account.connect(withToken: token)
        token = ""
    }
}

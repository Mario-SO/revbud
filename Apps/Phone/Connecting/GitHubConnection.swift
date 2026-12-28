import Accounts
import DesignSystem
import SwiftUI

/// Connects revbud to GitHub, or says who is connected. It is the same wherever it is needed.
struct GitHubConnection: View {
    /// Whose repositories a new token should read, when that is known.
    var owner: String?
    /// Starts with room for another token, where the one there is may not do enough.
    var replacesToken = false

    @Environment(Account.self) private var account
    @Environment(\.openURL) private var openURL
    @State private var isUsingToken = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            switch account.status {
            case .signedOut:
                if isUsingToken || !account.offersCode {
                    TokenEntry(owner: owner)
                } else {
                    Button { account.connect() } label: { Text("Connect GitHub").frame(maxWidth: .infinity) }
                        .buttonStyle(.mainAction).buttonBorderShape(.capsule).controlSize(.large)
                    Button("Use a token instead") { isUsingToken = true }.font(.subheadline)
                }
            case .starting: ProgressView().frame(maxWidth: .infinity, minHeight: 48)
            case .waiting(let code): CodeEntry(code: code)
            case .signedIn(let connection):
                Label("Connected as \(connection.name)", systemImage: "checkmark.circle.fill")
                if isUsingToken || replacesToken { TokenEntry(owner: owner) }
                HStack(spacing: 20) {
                    Button("Change access") { openURL(connection.accessPage) }
                    if !isUsingToken, !replacesToken { Button("Use another token") { isUsingToken = true } }
                }
                .font(.subheadline.weight(.medium))
            }
            if let problem = account.problem {
                Text(problem.explanation).font(.subheadline).foregroundStyle(.palette(\.removed))
            }
        }
        // Rows of a list are pressed as a whole otherwise.
        .buttonStyle(.borderless)
        .foregroundStyle(.palette(\.text))
        .padding(.vertical, 4)
        .animation(.easeOut(duration: 0.2), value: account.status)
        .onChange(of: account.connection) { isUsingToken = false }
        .sensoryFeedback(.success, trigger: account.connection) { $1 != nil }
    }
}

/// The code to type on GitHub, while revbud waits for it.
private struct CodeEntry: View {
    let code: SignInCode

    @Environment(Account.self) private var account
    @Environment(\.openURL) private var openURL

    var body: some View {
        Text("Enter this code on GitHub to connect.").font(.subheadline)
        Text(code.text)
            .font(.title.monospaced().bold())
            .textSelection(.enabled)
            .accessibilityLabel(code.text.map(String.init).joined(separator: " "))
        Button {
            UIPasteboard.general.string = code.text
            openURL(code.page)
        } label: { Text("Copy code and open GitHub").frame(maxWidth: .infinity) }
            .buttonStyle(.mainAction).buttonBorderShape(.capsule).controlSize(.large)
        Button("Cancel") { account.cancel() }.font(.subheadline)
    }
}

/// Two steps: make a token on GitHub, where everything is filled in, and bring it back.
private struct TokenEntry: View {
    let owner: String?

    @Environment(Account.self) private var account
    @Environment(\.openURL) private var openURL
    @AppStorage(PostingPreference.isOn) private var postsReviews = true
    @State private var token = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            step(1, "Make a token. GitHub’s form is filled in already: choose your repositories, and copy it.")
            Button { openURL(account.tokenPage(for: owner, canPost: postsReviews)) } label: {
                Label("Open GitHub", systemImage: "arrow.up.right").frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered).buttonBorderShape(.capsule).controlSize(.large)
        }
        VStack(alignment: .leading, spacing: 6) {
            step(2, "Come back and paste it.")
            HStack(spacing: 8) {
                SecureField("Token", text: $token).textContentType(.password).submitLabel(.go).onSubmit(connect)
                if token.isEmpty {
                    PasteButton(payloadType: String.self) { pasted in
                        Task { @MainActor in
                            token = pasted.first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                            connect()
                        }
                    }
                    .labelStyle(.titleOnly).buttonBorderShape(.capsule).tint(PaletteStyle.palette(\.pen))
                } else {
                    Button("Connect", action: connect).buttonStyle(.mainAction).buttonBorderShape(.capsule)
                }
            }
            .padding(.leading, 16)
            .padding(.trailing, 6)
            .frame(minHeight: 48)
            .background(.palette(\.text).opacity(0.07), in: .capsule)
        }
        Text("It stays in this iPhone’s keychain.").font(.footnote).foregroundStyle(.palette(\.secondaryText))
    }

    private func step(_ number: Int, _ words: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(number).").monospacedDigit().foregroundStyle(.palette(\.secondaryText))
            Text(words).fixedSize(horizontal: false, vertical: true)
        }
        .font(.subheadline)
    }

    private func connect() {
        guard !token.isEmpty else { return }
        account.connect(withToken: token)
        token = ""
    }
}

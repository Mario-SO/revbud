import Accounts
import DesignSystem
import PullRequests
import SwiftUI

/// Connects GitHub in three steps. The link opens GitHub's form filled in, and the picture beside
/// this shows the two things that are left to choose there.
struct ConnectingPage: View {
    @Environment(Account.self) private var account

    var body: some View {
        TourColumn("Connect GitHub", "It opens private pull requests and lists the ones waiting for you. Public ones work without it.") {
            if let connection = account.connection {
                Connected(name: connection.name).arrives(0)
            } else if account.offersCode {
                GitHubConnection().arrives(2)
            } else {
                TokenSteps()
            }
        }
    }
}

private struct TokenSteps: View {
    @Environment(Account.self) private var account
    @Environment(\.openURL) private var openURL
    @AppStorage(PostingPreference.isOnKey) private var postsReviews = PostingPreference.startsOn
    @State private var isForOrganization = false
    @State private var organization = ""
    @State private var token = ""
    @State private var hasOpenedForm = false
    @FocusState private var focused: Field?

    private enum Field { case organization, token }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            step(1, "Whose repositories do you review?") {
                Picker("Whose repositories", selection: $isForOrganization) {
                    Text("My own").tag(false)
                    Text("An organization’s").tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                if isForOrganization {
                    TextField("Organization", text: $organization, prompt: Text("Its name in github.com/name"))
                        .textFieldStyle(.roundedBorder)
                        .focused($focused, equals: .organization)
                        .onSubmit(openForm)
                    quiet("It may have to approve your token before it can read anything private.")
                } else {
                    quiet("A token reads the repositories of one owner.")
                }
            }
            .arrives(2)

            step(2, "Make a token on GitHub") {
                openButton
                quiet("The link fills it in. Only the two parts marked in the picture are left for you.")
            }
            .arrives(3)

            step(3, "Paste it here") {
                HStack {
                    SecureField("GitHub token", text: $token, prompt: Text("github_pat_…"))
                        .labelsHidden()
                        .textFieldStyle(.roundedBorder)
                        .focused($focused, equals: .token)
                        .onSubmit(connect)
                    connectButton
                }
                if let problem = account.problem {
                    Text(problem.explanation)
                        .foregroundStyle(.palette(\.removed))
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    quiet("It stays in your Mac’s Keychain.")
                }
            }
            .arrives(4)
        }
        .font(.system(size: 13))
        .onChange(of: isForOrganization) { if isForOrganization { Task { focused = .organization } } }
    }

    /// The main action is whatever comes next: the form first, and then the token from it.
    private var isTokenNext: Bool { hasOpenedForm || !token.isEmpty }

    @ViewBuilder
    private var openButton: some View {
        let button = Button("Open GitHub’s form", systemImage: "arrow.up.right", action: openForm)
        if isTokenNext { button.buttonStyle(.bordered) } else { button.buttonStyle(.mainAction) }
    }

    @ViewBuilder
    private var connectButton: some View {
        if account.status == .starting {
            ProgressView().controlSize(.small)
        } else if isTokenNext {
            Button("Connect", action: connect).buttonStyle(.mainAction).disabled(token.isEmpty)
        } else {
            Button("Connect", action: connect).disabled(true)
        }
    }

    private func openForm() {
        let organization = organization.trimmingCharacters(in: .whitespaces)
        openURL(account.tokenPage(for: isForOrganization && !organization.isEmpty ? organization : nil, canPost: postsReviews))
        hasOpenedForm = true
        // Ready for ⌘V when they come back.
        focused = .token
    }

    private func connect() {
        guard !token.isEmpty else { return }
        account.connect(withToken: token)
        token = ""
    }

    private func step(_ number: Int, _ title: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number, format: .number)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .frame(width: 22, height: 22)
                .background(.palette(\.text).opacity(0.1), in: .circle)
            VStack(alignment: .leading, spacing: 9) {
                Text(title).font(.system(size: 14, weight: .semibold)).frame(minHeight: 22)
                content()
            }
        }
    }

    private func quiet(_ words: LocalizedStringKey) -> some View {
        Text(words)
            .lineSpacing(2)
            .foregroundStyle(.palette(\.secondaryText))
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Says that it worked, and what came of it.
private struct Connected: View {
    let name: String

    @Environment(Inbox.self) private var inbox

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 26))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("Connected as \(name)").font(.system(size: 15, weight: .semibold))
                Text(news).font(.system(size: 13)).foregroundStyle(.palette(\.secondaryText))
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(.palette(\.raised), in: .rect(cornerRadius: 12, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.palette(\.text).opacity(0.08)) }
    }

    private var news: LocalizedStringKey {
        switch inbox.list?.toReview.count {
        case nil: inbox.problem == nil ? "Looking for pull requests waiting for you…" : "You can change what revbud may read in Settings."
        case 0?: "No pull request is waiting for you."
        case let count?: "^[\(count) pull request](inflect: true) waiting for your review."
        }
    }
}

/// What connecting was for: the pull requests that wait, as they will be listed after the tour.
struct WaitingPicture: View {
    @Environment(Inbox.self) private var inbox

    var body: some View {
        let waiting = (inbox.list?.toReview ?? []).prefix(6)

        VStack(alignment: .leading, spacing: 2) {
            if waiting.isEmpty {
                Text(inbox.list == nil ? "Looking…" : "Nothing is waiting. New ones will be listed here.")
                    .foregroundStyle(.palette(\.secondaryText))
                    .frame(maxWidth: .infinity)
            } else {
                Text("Waiting for your review")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.palette(\.secondaryText))
                    .padding(.leading, 18)
                    .frame(height: 24)
                    .arrives(0)
                ForEach(Array(waiting.enumerated()), id: \.element.id) { index, one in
                    WaitingRow(waiting: one, showsAuthor: true, commentCount: nil, isSelected: false).arrives(index + 1)
                }
            }
        }
        .id(waiting.count)
        .frame(maxWidth: 520)
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.palette(\.background))
        .allowsHitTesting(false)
    }
}

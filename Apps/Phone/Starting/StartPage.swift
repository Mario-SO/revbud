import Accounts
import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// The last page is the start: a link opens at once, and with GitHub connected, whatever waits for
/// the person is right here.
struct StartPage: View {
    let finish: () -> Void

    @Environment(ReviewDesk.self) private var desk
    @Environment(Account.self) private var account
    @Environment(Inbox.self) private var inbox
    @State private var isConnecting = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("What will you review?").font(.system(size: 34, weight: .bold)).tracking(-0.6).accessibilityAddTraits(.isHeader)
                    Text("Paste a link to any public pull request. No account needed.").foregroundStyle(.palette(\.secondaryText))
                }
                .arrives(0)
                VStack(alignment: .leading, spacing: 14) {
                    LinkField()
                    suggestion
                    OpeningProblem()
                }
                .arrives(1)
                yours.arrives(2)
            }
            .padding(.horizontal, 24)
            .padding(.top, 28)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaBar(edge: .bottom) {
            Button(action: finish) { Text("Look around first").font(.body.weight(.medium)).frame(minHeight: 44).contentShape(.rect) }
                .buttonStyle(.pressed)
                .padding(.bottom, 8)
        }
        .animation(.easeOut(duration: 0.25), value: account.connection)
        .animation(.easeOut(duration: 0.25), value: inbox.list)
        .animation(.easeOut(duration: 0.25), value: isConnecting)
    }

    /// For whoever has no link at hand: a real one, small enough to read in a minute.
    @ViewBuilder
    private var suggestion: some View {
        if let link = PullRequestLink("https://github.com/emilkowalski/sonner/pull/544") {
            Button { Task { await desk.open(link) } } label: {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("No link at hand? Try this one").font(.subheadline.weight(.medium))
                        Text("More swipe directions for Sonner’s toasts").font(.footnote).foregroundStyle(.palette(\.secondaryText))
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.right").font(.footnote.weight(.semibold)).foregroundStyle(.palette(\.secondaryText))
                }
                .frame(minHeight: 44)
                .contentShape(.rect)
            }
            .buttonStyle(.pressed)
            .padding(.horizontal, 18)
            .disabled(isOpening)
        }
    }

    private var isOpening: Bool { if case .opening = desk.activity { true } else { false } }

    @ViewBuilder
    private var yours: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Your own").font(.headline)
            if account.connection != nil {
                waiting
            } else if isConnecting {
                GitHubConnection()
            } else {
                Text("Connect GitHub to open private ones, see which wait for you, and post what you say.")
                    .font(.subheadline).foregroundStyle(.palette(\.secondaryText)).fixedSize(horizontal: false, vertical: true)
                Button { isConnecting = true } label: { Text("Connect GitHub").frame(maxWidth: .infinity) }
                    .buttonStyle(.quiet)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(.palette(\.raised), in: .rect(cornerRadius: 26, style: .continuous))
    }

    @ViewBuilder
    private var waiting: some View {
        let list = Array(((inbox.list?.toReview ?? []) + (inbox.list?.opened ?? [])).prefix(6))

        if list.isEmpty {
            if inbox.isAsking { ProgressView().frame(maxWidth: .infinity) } else {
                Text(inbox.problem?.explanation ?? "Connected. Nothing waits for you right now.").font(.subheadline).foregroundStyle(.palette(\.secondaryText))
            }
        } else {
            VStack(spacing: 14) { ForEach(list) { WaitingRow(waiting: $0, showsAuthor: true) } }.buttonStyle(.pressed)
        }
    }
}

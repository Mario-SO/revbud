import Accounts
import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// Beside the diff: what the pull request is for, what its checks found, and what was said.
struct ConversationPanel: View {
    let review: Review

    @Environment(ReviewDesk.self) private var desk
    @Environment(ReadingSession.self) private var session
    @Environment(Markup.self) private var markup
    @Environment(Account.self) private var account
    @Environment(\.openSettings) private var openSettings
    @AppStorage(SettingsPane.key) private var settingsPane = SettingsPane.gitHub

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 22) {
                about
                if let conversation = desk.conversation {
                    checks(conversation.checks)
                    ownComments
                    description
                    code(conversation.discussions)
                    messages(conversation.messages)
                } else {
                    // Up here, where checks would be, or nobody would notice that they are missing.
                    if let problem = desk.conversationProblem {
                        trouble(problem)
                    } else if account.isKnown, account.connection == nil, !session.wantsConversation {
                        invitation
                    } else {
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            quiet("Reading checks and comments…")
                        }
                    }
                    ownComments
                    description
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 20)
            .slimScrollBar()
        }
        .contentMargins(.top, 10, for: .scrollContent)
        .scrollEdgeEffectStyle(.soft, for: .top)
        .safeAreaBar(edge: .top, spacing: 0) { header }
        .environment(\.gutter, .none)
        .floatingPane()
    }

    private var header: some View {
        HStack(spacing: 2) {
            Text("Conversation").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(.palette(\.text))
            Spacer()
            QuietButton("Open on GitHub", systemImage: "arrow.up.forward.app") { session.perform(.openOnGitHub) }
            QuietButton("Close (i)", systemImage: "xmark") { session.hideConversation() }
        }
        .focusable(false)
        .padding(.leading, 14)
        .padding(.trailing, 6)
        .frame(height: WindowLayout.headerHeight)
    }

    private var about: some View {
        let pullRequest = review.pullRequest

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                if let state = pullRequest.state { StateLabel(state: state) }
                Text(pullRequest.author).fontWeight(.medium).foregroundStyle(.palette(\.text)).lineLimit(1)
            }
            // The base first, as in "into main from fix".
            Text("\(Text(pullRequest.base.name).monospaced()) ← \(Text(pullRequest.head.name).monospaced())")
                .font(.system(size: 11.5))
                .foregroundStyle(.palette(\.secondaryText))
                .lineLimit(2)
                .truncationMode(.middle)
                .textSelection(.enabled)
                .accessibilityLabel("Into \(pullRequest.base.name) from \(pullRequest.head.name)")
        }
        .font(.system(size: 12.5))
    }

    @ViewBuilder
    private func checks(_ checks: [Check]?) -> some View {
        if let checks, !checks.isEmpty {
            section("Checks") { ChecksList(checks: checks).padding(.horizontal, -6) }
        } else if checks == nil {
            section("Checks") { quiet("GitHub doesn’t let revbud see the checks of this repository.") }
        }
    }

    @ViewBuilder
    private var description: some View {
        section("Description") {
            if let text = review.pullRequest.description, !text.isEmpty {
                ProseView(text: text).equatable().font(.system(size: 13)).foregroundStyle(.palette(\.text))
            } else {
                quiet("There is no description.")
            }
        }
    }

    /// Where a comment on everything at once is written and kept.
    private var ownComments: some View {
        let draft = markup.draft.flatMap { $0.subject == .pullRequest ? $0 : nil }
        let hidden = session.commentsOnGitHub
        let comments = review.commentsOnTheWhole.filter { !hidden.contains($0.id) }

        return section("Your comments") {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(comments) { comment in
                    if let draft, draft.comment == comment.id {
                        Composer(draft: draft)
                    } else {
                        CommentNote(comment: comment, number: markup.number(of: comment, in: review), pane: nil)
                    }
                }
                if let draft, draft.comment == nil {
                    Composer(draft: draft)
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 8) {
                            commentButton
                            KeyCaps("gc")
                        }
                        commentButton
                    }
                    .focusable(false)
                    .padding(.vertical, comments.isEmpty ? 0 : 8)
                    .padding(.leading, comments.isEmpty ? -6 : 8)
                }
            }
            .background(.palette(\.raised).opacity(comments.isEmpty && draft == nil ? 0 : 1))
            .clipShape(.rect(cornerRadius: 8))
        }
    }

    private var commentButton: some View {
        Button("Comment on the whole pull request") { session.perform(.commentOnPullRequest) }
            .buttonStyle(WordButtonStyle())
            .fixedSize()
    }

    @ViewBuilder
    private func code(_ discussions: [Discussion]) -> some View {
        if !discussions.isEmpty {
            section("On the code", count: discussions.count) {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(discussions) { DiscussionRow(discussion: $0) }
                }
                .padding(.horizontal, -6)
            }
        }
    }

    @ViewBuilder
    private func messages(_ messages: [Message]) -> some View {
        if !messages.isEmpty {
            section("Comments", count: messages.count) {
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(messages) { MessageView(message: $0) }
                }
            }
        }
    }

    /// The panel stays open from one pull request to the next, and reading all of this for each
    /// would soon use up what GitHub answers without an account.
    private var invitation: some View {
        VStack(alignment: .leading, spacing: 8) {
            quiet("Connect GitHub to see checks and comments automatically. Without an account it answers only 60 requests an hour.")
            HStack(spacing: 8) {
                Button("Show them now") { session.wantsConversation = true }
                Button("Connect…") {
                    settingsPane = .gitHub
                    openSettings()
                }
                .buttonStyle(WordButtonStyle())
            }
        }
    }

    private func trouble(_ problem: PullRequestProblem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            quiet(LocalizedStringKey(problem.explanation))
            Button("Try again") { Task { await desk.readConversation() } }
        }
    }

    private func quiet(_ words: LocalizedStringKey) -> some View {
        Text(words)
            .font(.system(size: 12.5))
            .foregroundStyle(.palette(\.secondaryText))
            .fixedSize(horizontal: false, vertical: true)
    }

    private func section(_ title: LocalizedStringKey, count: Int? = nil, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(title)
                if let count { Text(count, format: .number).monospacedDigit().opacity(0.7) }
            }
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(.palette(\.secondaryText))
            .accessibilityAddTraits(.isHeader)
            content()
        }
    }
}

/// A discussion in one line. A click goes to its code, or unfolds it where that code is gone.
private struct DiscussionRow: View {
    let discussion: Discussion

    @Environment(ReadingSession.self) private var session
    @State private var isHovered = false
    @State private var isOpen = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button { if discussion.isInDiff { session.show(discussion) } else { isOpen.toggle() } } label: {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(place).fontWeight(.medium).truncationMode(.middle)
                        if let state { Text(state).foregroundStyle(.palette(\.secondaryText)).fixedSize() }
                    }
                    Text("\(discussion.messages[0].author): \(discussion.messages[0].excerpt)")
                        .foregroundStyle(.palette(\.secondaryText))
                }
                .font(.system(size: 12))
                .lineLimit(1)
                .opacity(discussion.isResolved ? 0.6 : 1)
                .padding(.horizontal, 6)
                .padding(.vertical, 5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.palette(\.text).opacity(isHovered ? 0.06 : 0), in: .rect(cornerRadius: 6))
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .focusable(false)
            .onHover { isHovered = $0 }
            .help(discussion.path)

            if isOpen {
                ForEach(discussion.messages) { MessageView(message: $0) }.padding(.horizontal, 6)
            }
        }
    }

    private var place: String {
        let name = discussion.path.split(separator: "/").last.map(String.init) ?? discussion.path
        guard !discussion.isOutdated else { return name }
        return switch discussion.position {
        case .old(let number), .new(let number): "\(name):\(number)"
        case nil: name
        }
    }

    private var state: String? { discussion.isResolved ? "Resolved" : discussion.isOutdated ? "Outdated" : nil }
}

struct StateLabel: View {
    let state: PullRequest.State

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbol).font(.system(size: 9.5, weight: .bold))
            Text(state.label)
        }
        .font(.system(size: 11.5, weight: .semibold))
        .foregroundStyle(color)
        .padding(.horizontal, 7)
        .frame(height: 20)
        .background(color.opacity(0.13), in: .capsule)
        .fixedSize()
    }

    private var symbol: String {
        switch state {
        case .open: "arrow.triangle.pull"
        case .draft: "pencil"
        case .merged: "arrow.triangle.merge"
        case .closed: "xmark"
        }
    }

    private var color: PaletteStyle {
        switch state {
        case .open: .palette(\.added)
        case .closed: .palette(\.removed)
        case .draft, .merged: .palette(\.secondaryText)
        }
    }
}

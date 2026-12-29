import Accounts
import Appearance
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

    @AppStorage(ReadingPreference.hidesBots) private var hidesBots = false
    @AppStorage(ReadingPreference.showsNewestFirst) private var showsNewestFirst = false

    private static let ownPlace = "own comments"

    var body: some View {
        ScrollViewReader { place in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 24) {
                    about
                    if desk.conversation == nil { missing }
                    if hasOwnComments { ownComments.id(Self.ownPlace) }
                    description
                    if let conversation = desk.conversation {
                        checks(conversation.checks)
                        code(conversation.discussions)
                        messages(conversation.messages)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 28)
                .slimScrollBar()
            }
            // It may have been scrolled far down by the time someone starts to write.
            .onChange(of: draft) { before, draft in
                if before == nil, draft != nil { Task { place.scrollTo(Self.ownPlace) } }
            }
        }
        .contentMargins(.top, 14, for: .scrollContent)
        .scrollEdgeEffectStyle(.soft, for: .top)
        .safeAreaBar(edge: .top, spacing: 0) { header }
        .environment(\.gutter, .none)
        .floatingPane()
    }

    private var header: some View {
        HStack(spacing: 2) {
            PageLink(link: review.pullRequest.link, color: review.pullRequest.state?.color ?? \.link) { session.perform(.openOnGitHub) }
            Spacer(minLength: 8)
            QuietButton("Comment on the whole pull request (gc)", systemImage: "plus.bubble") { session.perform(.commentOnPullRequest) }
            QuietButton("Close (i)", systemImage: "xmark") { session.hideConversation() }
        }
        .focusable(false)
        .padding(.leading, 18)
        .padding(.trailing, 6)
        .frame(height: WindowLayout.headerHeight)
    }

    private var about: some View {
        let pullRequest = review.pullRequest

        return VStack(alignment: .leading, spacing: 11) {
            Text(pullRequest.title)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(.palette(\.text))
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 7) {
                Face(name: pullRequest.author, isBot: false, picture: pullRequest.authorPicture, size: 20)
                Text(pullRequest.author).fontWeight(.semibold).foregroundStyle(.palette(\.text)).lineLimit(1)
                if let state = pullRequest.state { StateLabel(state: state) }
                Spacer(minLength: 8)
                Text("^[\(pullRequest.changedFileCount) file](inflect: true)").foregroundStyle(.palette(\.secondaryText)).fixedSize()
                ChangeCount(additions: pullRequest.additions, deletions: pullRequest.deletions, font: .system(size: 12.5)).fixedSize()
            }
            .font(.system(size: 12.5))
            // The base first, as in "into main from fix".
            Text("\(Text(pullRequest.base.name).monospaced()) ← \(Text(pullRequest.head.name).monospaced())")
                .font(.system(size: 11.5))
                .foregroundStyle(.palette(\.secondaryText))
                .lineLimit(2)
                .truncationMode(.middle)
                .textSelection(.enabled)
                .accessibilityLabel("Into \(pullRequest.base.name) from \(pullRequest.head.name)")
            Rectangle().fill(.palette(\.text).opacity(0.09)).frame(height: 1).padding(.horizontal, -18).padding(.top, 5)
        }
    }

    /// Up here, or nobody would notice that checks and comments aren't there.
    @ViewBuilder
    private var missing: some View {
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
    }

    /// How they stand is beside the title, so the list can stay folded.
    @ViewBuilder
    private func checks(_ checks: [Check]?) -> some View {
        if let checks, let summary = checks.summary {
            PanelSection(title: "Checks", startsOpen: false) {
                ChecksList(checks: checks).padding(.horizontal, -6)
            } end: {
                HStack(spacing: 5) {
                    CheckSymbol(state: summary).accessibilityHidden(true)
                    Text(checks.announcement).foregroundStyle(.palette([.failed, .needsAction].contains(summary) ? \.removed : \.secondaryText))
                }
                .font(.system(size: 12))
                .lineLimit(1)
            }
        } else if checks == nil {
            PanelSection(title: "Checks") { quiet("GitHub doesn’t let revbud see the checks of this repository.") }
        }
    }

    private var description: some View {
        PanelSection(title: "Description") {
            if let text = review.pullRequest.description, !text.isEmpty {
                ProseView(text: text, isRoomy: true).equatable()
            } else {
                quiet("There is no description.")
            }
        }
    }

    private var draft: Markup.Draft? { markup.draft.flatMap { $0.subject == .pullRequest ? $0 : nil } }

    private var hasOwnComments: Bool {
        let hidden = session.commentsOnGitHub
        return draft != nil || review.commentsOnTheWhole.contains { !hidden.contains($0.id) }
    }

    /// Where a comment on everything at once is written and kept.
    private var ownComments: some View {
        let hidden = session.commentsOnGitHub
        let comments = review.commentsOnTheWhole.filter { !hidden.contains($0.id) }

        return PanelSection(title: "Your comments") {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(comments) { comment in
                    if let draft, draft.comment == comment.id {
                        Composer(draft: draft)
                    } else {
                        CommentNote(comment: comment, number: markup.number(of: comment, in: review), pane: nil)
                    }
                }
                if let draft, draft.comment == nil { Composer(draft: draft) }
            }
            .background(.palette(\.raised))
            .bordered()
        }
    }

    @ViewBuilder
    private func code(_ discussions: [Discussion]) -> some View {
        if !discussions.isEmpty {
            PanelSection(title: "On the code", count: discussions.count) {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(discussions) { DiscussionRow(discussion: $0) }
                }
                .padding(4)
                .bordered()
            }
        }
    }

    @ViewBuilder
    private func messages(_ messages: [Message]) -> some View {
        if !messages.isEmpty {
            let fromPeople = messages.filter { !$0.isBot }
            let botCount = messages.count - fromPeople.count
            let shown = hidesBots ? fromPeople : messages

            PanelSection(title: "Comments", count: messages.count) {
                if shown.isEmpty {
                    quiet("^[\(botCount) comment](inflect: true) from bots hidden.")
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(showsNewestFirst ? shown.reversed() : shown) { MessageView(message: $0, isCard: true) }
                    }
                }
            } end: {
                ViewThatFits(in: .horizontal) {
                    choices(botCount: botCount)
                    choices(botCount: botCount).labelStyle(.iconOnly)
                }
                .padding(.trailing, -6)
            }
        }
    }

    private func choices(botCount: Int) -> some View {
        HStack(spacing: 2) {
            if botCount > 0 {
                SmallButton(hidesBots ? "\(botCount) hidden" : "Hide bots", symbol: hidesBots ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease") { hidesBots.toggle() }
                    .help(hidesBots ? "Show comments from bots" : "Hide comments from bots")
            }
            SmallButton(showsNewestFirst ? "Newest first" : "Oldest first", symbol: "arrow.up.arrow.down") { showsNewestFirst.toggle() }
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
}

/// Which pull request this is, and the way to its page.
private struct PageLink: View {
    let link: PullRequestLink
    let color: KeyPath<Palette, HexColor> & Sendable
    let open: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: open) {
            HStack(spacing: 5) {
                Text(link.repositoryName).foregroundStyle(.palette(\.secondaryText)).truncationMode(.head)
                Text(verbatim: "#\(link.number)").fontWeight(.medium).foregroundStyle(PaletteStyle.palette(color)).fixedSize()
                Image(systemName: "arrow.up.forward.square").font(.system(size: 11)).foregroundStyle(PaletteStyle.palette(color)).opacity(isHovered ? 1 : 0.7)
            }
            .font(.system(size: 12.5))
            .lineLimit(1)
            .contentShape(.rect)
        }
        .buttonStyle(.pressed)
        .onHover { isHovered = $0 }
        .help("Open on GitHub")
        .accessibilityLabel("Open \(link.description) on GitHub")
    }
}

/// A choice about a section, beside its title.
private struct SmallButton: View {
    let title: LocalizedStringKey
    let symbol: String
    let action: () -> Void

    @State private var isHovered = false

    init(_ title: LocalizedStringKey, symbol: String, action: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Label { Text(title).monospacedDigit() } icon: { Image(systemName: symbol).font(.system(size: 10, weight: .medium)) }
            .labelIconToTitleSpacing(4)
            .font(.system(size: 12))
            .foregroundStyle(.palette(isHovered ? \.text : \.secondaryText))
            .padding(.horizontal, 6)
            .frame(height: 22)
            .background(.palette(\.text).opacity(isHovered ? 0.07 : 0), in: .rect(cornerRadius: 6))
            .contentShape(.rect)
        }
        .buttonStyle(.pressed)
        .focusable(false)
        .fixedSize()
        .onHover { isHovered = $0 }
    }
}

/// A part of the panel, that can be folded for as long as the review is open.
private struct PanelSection<Content: View, End: View>: View {
    let title: LocalizedStringResource
    var count: Int?
    var startsOpen = true
    @ViewBuilder let content: Content
    /// At the other end of the title.
    @ViewBuilder let end: End

    @Environment(ReadingSession.self) private var session
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var isHovered = false

    private var key: String { "section \(title.key)" }
    private var isOpen: Bool { startsOpen != session.toggledMessages.contains(key) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Button { session.toggledMessages.formSymmetricDifference([key]) } label: {
                    HStack(spacing: 6) {
                        Text(title)
                        if let count { Text("(\(count))").monospacedDigit() }
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9, weight: .semibold))
                            .rotationEffect(.degrees(isOpen ? 90 : 0))
                            .animation(reducesMotion ? nil : .easeOut(duration: 0.12), value: isOpen)
                            .opacity(0.7)
                    }
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.palette(isHovered ? \.text : \.secondaryText))
                    .fixedSize()
                    .frame(height: 22)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .focusable(false)
                .onHover { isHovered = $0 }
                .accessibilityValue(isOpen ? "Open" : "Folded")
                .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                end
            }
            if isOpen { content }
        }
    }
}

extension PanelSection where End == EmptyView {
    init(title: LocalizedStringResource, count: Int? = nil, startsOpen: Bool = true, @ViewBuilder content: () -> Content) {
        self.init(title: title, count: count, startsOpen: startsOpen, content: content) {}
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
        StateBadge(state.label, symbol: symbol, color: state.color)
    }

    private var symbol: String {
        switch state {
        case .open: "arrow.triangle.pull"
        case .draft: "pencil"
        case .merged: "arrow.triangle.merge"
        case .closed: "xmark"
        }
    }
}

private extension PullRequest.State {
    var color: KeyPath<Palette, HexColor> & Sendable {
        switch self {
        case .open: \.added
        case .closed: \.removed
        case .draft, .merged: \.secondaryText
        }
    }
}

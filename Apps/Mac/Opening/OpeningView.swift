import Accounts
import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// The first thing anyone sees: one field for a link, and past reviews once there are any.
struct OpeningView: View {
    @Environment(ReviewDesk.self) private var desk
    @Environment(Account.self) private var account
    @Environment(Inbox.self) private var inbox
    @Environment(Updater.self) private var updater
    @AppStorage(OpeningPreference.showsWaitingList) private var showsWaitingList = true
    @AppStorage(OpeningPreference.section) private var section: OpeningList.Section?
    @AppStorage(OpeningPreference.repository) private var repository: String?
    @AppStorage(OpeningPreference.hidesDrafts) private var hidesDrafts = false
    @State private var text = ""
    /// Set by Return on something that isn't a link, until it changes.
    @State private var isNoLink = false
    /// The pull request the arrows are on.
    @State private var selected: Review.ID?
    @FocusState private var isFieldFocused: Bool

    /// The lists that show all they have.
    @State private var unfolded: Set<OpeningList.Section> = []
    @State private var height: CGFloat = 0

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(spacing: 28) {
                    VStack(spacing: 12) {
                        linkField
                        if waiting != nil || repositories.count > 1 { filterBar }
                    }
                    lists
                }
                .frame(maxWidth: 560)
                .padding(40)
                // The field stays where it is while the lists come and go under it.
                .padding(.top, max(0, height * 0.16 - 20))
                .frame(maxWidth: .infinity)
                .slimScrollBar()
            }
            .onChange(of: selected) { if let selected { scroll.scrollTo(selected) } }
        }
        .scrollBounceBehavior(.basedOnSize)
        .onGeometryChange(for: CGFloat.self, of: \.size.height) { height = $0 }
        .overlay(alignment: .topTrailing) {
            HStack(spacing: 10) {
                if let version = updater.available {
                    Button { updater.check() } label: {
                        HStack(spacing: 5) {
                            Text("Update to \(version)")
                            Image(systemName: "arrow.up").imageScale(.small).fontWeight(.semibold).accessibilityHidden(true)
                        }
                    }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                }
                SettingsButton()
            }
            .padding(WindowLayout.margin)
        }
        .floatingPane()
        .padding(WindowLayout.margin)
        .defaultFocus($isFieldFocused, true)
        // The default only counts for a new window, not for coming back here from a review.
        .onAppear { Task { isFieldFocused = true } }
        .onKeyPress(phases: [.down, .repeat], action: read)
        .onChange(of: text) {
            isNoLink = false
            selected = isFiltering ? links.first : nil
        }
        .onChange(of: filter) { selected = isFiltering ? links.first : nil }
    }

    private var isFiltering: Bool { link == nil && !text.trimmingCharacters(in: .whitespaces).isEmpty }

    private var list: OpeningList {
        OpeningList(waiting: waiting, reviews: desk.recentReviews, words: isFiltering ? text : "", filter: filter)
    }

    private var waiting: WaitingList? { showsWaitingList ? inbox.list : nil }

    private var repositories: [String] { OpeningList.repositories(waiting: waiting, reviews: desk.recentReviews) }

    /// What was chosen, but for what there is nothing of now: a list GitHub hasn't sent, or a
    /// repository whose last pull request is gone.
    private var filter: OpeningFilter {
        OpeningFilter(
            section: waiting == nil ? nil : section,
            repository: repository.flatMap { chosen in repositories.first { $0.lowercased() == chosen.lowercased() } },
            hidesDrafts: hidesDrafts
        )
    }

    private var filterBar: some View {
        OpeningFilterBar(
            section: $section, repository: Binding { filter.repository } set: { repository = $0 }, hidesDrafts: $hidesDrafts,
            counts: waiting == nil ? nil : list.counts, repositories: repositories
        )
    }

    /// Those that show, from top to bottom.
    private var links: [PullRequestLink] {
        shown(list.toReview, of: .toReview).map(\.link) + shown(list.opened, of: .opened).map(\.link)
            + shown(list.recent, of: .recent).map(\.id)
    }

    /// Fewer beside a problem, which needs room to be explained.
    private func shown<Row>(_ rows: [Row], of section: OpeningList.Section) -> ArraySlice<Row> {
        rows.prefix(isFiltering || filter.section == section || unfolded.contains(section) ? .max : desk.problem == nil ? 6 : 3)
    }

    private var link: PullRequestLink? { PullRequestLink(text) }

    private var isOpening: Bool {
        if case .opening = desk.activity { true } else { false }
    }

    private var linkField: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                TextField(hasLists ? "Paste a pull request link, or find one below" : "Paste a pull request link", text: $text)
                    .textFieldStyle(.plain)
                    .font(.title3)
                    .focused($isFieldFocused)
                    .onSubmit(open)

                if isOpening {
                    ProgressView().controlSize(.small)
                } else {
                    Button("Open", action: open)
                        .buttonStyle(.mainAction)
                        .buttonBorderShape(.capsule)
                        .disabled(link == nil && selected == nil)
                }
            }
            .padding(.leading, 18)
            .padding(.trailing, 10)
            .frame(height: 52)
            .background(.palette(\.raised), in: .capsule)
            .overlay { Capsule().strokeBorder(.palette(\.secondaryText).opacity(0.25)) }

            if isNoLink {
                Text("This isn’t a pull request link. It should look like github.com/owner/repository/pull/123.")
                    .foregroundStyle(.palette(\.removed))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 18)
            } else if let problem = desk.problem {
                VStack(alignment: .leading, spacing: 12) {
                    Text(problem.reason.explanation).foregroundStyle(.palette(\.removed))
                    if problem.reason.isAboutAccess {
                        Text(accessAdvice).foregroundStyle(.palette(\.secondaryText))
                        GitHubConnection(owner: problem.link.owner)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 18)
            }
        }
    }

    private var accessAdvice: LocalizedStringKey {
        if case .signedIn = account.status {
            "If its repository is private, give revbud access to it on GitHub. Then open the link again."
        } else {
            "If its repository is private, connect GitHub to open it."
        }
    }

    private var hasLists: Bool { !repositories.isEmpty }

    @ViewBuilder
    private var lists: some View {
        let list = list

        VStack(alignment: .leading, spacing: 22) {
            waiting(list.toReview, "Waiting for your review", as: .toReview, of: list)
            waiting(list.opened, "Opened by you", as: .opened, of: list)
            section("Recent", list.recent, as: .recent) { review in
                RecentReviewRow(review: review, isSelected: review.id == selected)
            }
            if list.isEmpty, hasLists, filter != OpeningFilter() {
                HStack(spacing: 8) {
                    Text("Nothing matches the filter.")
                    Button("Show all") { (section, repository, hidesDrafts) = (nil, nil, false) }
                        .buttonStyle(WordButtonStyle())
                        .focusable(false)
                }
                .font(.callout)
                .foregroundStyle(.palette(\.secondaryText))
                .padding(.horizontal, 18)
            } else if showsWaitingList, !isFiltering, filter.section != .recent {
                WaitingNews()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func waiting(
        _ rows: [WaitingPullRequest], _ title: LocalizedStringKey, as kind: OpeningList.Section, of list: OpeningList
    ) -> some View {
        section(title, rows, as: kind) { waiting in
            WaitingRow(waiting: waiting, showsAuthor: kind == .toReview, commentCount: list.started[waiting.link], isSelected: waiting.link == selected)
        }
    }

    @ViewBuilder
    private func section<Row: Identifiable>(
        _ title: LocalizedStringKey, _ rows: [Row], as kind: OpeningList.Section, @ViewBuilder label: @escaping (Row) -> some View
    ) -> some View where Row.ID == PullRequestLink {
        let shown = shown(rows, of: kind)

        if !rows.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                // Recent reviews alone need no name, and a chosen list has it above.
                if filter.section == nil, kind != .recent || inbox.list?.isEmpty == false {
                    HStack(spacing: 6) {
                        Text(title)
                        if rows.count > shown.count { Text(rows.count, format: .number).monospacedDigit().opacity(0.7) }
                        Spacer()
                        if rows.count > shown.count, desk.problem == nil {
                            Button("Show all") { unfolded.insert(kind) }.buttonStyle(WordButtonStyle()).focusable(false)
                        }
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.palette(\.secondaryText))
                    .padding(.leading, 18)
                    .padding(.trailing, 12)
                    .frame(height: 24)
                    .accessibilityAddTraits(.isHeader)
                }
                ForEach(shown) { row in
                    Button { open(row.id) } label: { label(row) }
                        .buttonStyle(.pressed)
                        .focusable(false)
                        .id(row.id)
                }
            }
        }
    }

    private func open() {
        if let link = selected ?? link { open(link) } else { isNoLink = !text.isEmpty }
    }

    /// The arrows, and Vim's letters with Control, because letters alone are for the field.
    private func read(_ press: KeyPress) -> KeyPress.Result {
        let isControl = press.modifiers.contains(.control)

        switch press.key {
        case .downArrow: return select(by: 1)
        case .upArrow: return select(by: -1)
        case "n" where isControl, "j" where isControl: return select(by: 1)
        case "p" where isControl, "k" where isControl: return select(by: -1)
        case .escape:
            if text.isEmpty { Task { await desk.resume() } } else { text = "" }
            return .handled
        default: return .ignored
        }
    }

    /// From the field down through the lists and back.
    private func select(by step: Int) -> KeyPress.Result {
        guard !links.isEmpty else { return .ignored }
        let next = (selected.flatMap(links.firstIndex) ?? -1) + step
        selected = next < 0 ? nil : links[min(next, links.count - 1)]
        return .handled
    }

    private func open(_ link: PullRequestLink) {
        Task { await desk.open(link) }
    }
}

/// What there is to say when the list of waiting pull requests isn't there, or is empty.
private struct WaitingNews: View {
    @Environment(Account.self) private var account
    @Environment(Inbox.self) private var inbox
    @Environment(\.openSettings) private var openSettings
    @AppStorage(SettingsPane.key) private var settingsPane = SettingsPane.gitHub

    var body: some View {
        HStack(spacing: 8) {
            if account.connection == nil {
                // Not before it is known, or it would flash by at every start.
                if account.isKnown, account.status == .signedOut {
                    Text("Connect GitHub to see the pull requests waiting for you.")
                    Button("Connect…") {
                        settingsPane = .gitHub
                        openSettings()
                    }
                    .buttonStyle(WordButtonStyle())
                }
            } else if let problem = inbox.problem, inbox.list == nil {
                Text(problem.explanation).fixedSize(horizontal: false, vertical: true)
                Button("Try again") { Task { await inbox.ask() } }.buttonStyle(WordButtonStyle())
            } else if inbox.list == nil {
                ProgressView().controlSize(.small)
                Text("Looking for pull requests waiting for you…")
            } else if inbox.list?.isEmpty == true {
                Text("No pull request is waiting for you.")
            }
        }
        .font(.callout)
        .foregroundStyle(.palette(\.secondaryText))
        .padding(.horizontal, 18)
    }
}

private struct RecentReviewRow: View {
    let review: RecentReview
    let isSelected: Bool

    var body: some View {
        OpeningRow(title: review.title, isSelected: isSelected) {
            // The end tells two pull requests of one repository apart.
            Text(review.id.description).truncationMode(.head)
        } end: {
            Text("^[\(review.commentCount) comment](inflect: true)")
        }
        .help("\(review.title)\n\(review.id.description)")
    }
}

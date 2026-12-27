import Accounts
import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// The first thing anyone sees: one field for a link, and past reviews once there are any.
struct OpeningView: View {
    @Environment(ReviewDesk.self) private var desk
    @Environment(Account.self) private var account
    @State private var text = ""
    /// Set by Return on something that isn't a link, until it changes.
    @State private var isNoLink = false
    /// The recent review the arrows are on.
    @State private var selected: Review.ID?
    @FocusState private var isFieldFocused: Bool

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                linkField
                if !reviews.isEmpty { recentReviews }
            }
            .frame(maxWidth: 520)
            .padding(40)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .defaultScrollAnchor(.center, for: .alignment)
        .overlay(alignment: .topTrailing) { SettingsButton().padding(WindowLayout.margin) }
        .floatingPane()
        .padding(WindowLayout.margin)
        .defaultFocus($isFieldFocused, true)
        // The default only counts for a new window, not for coming back here from a review.
        .task { isFieldFocused = true }
        .onKeyPress(.downArrow) { select(by: 1) }
        .onKeyPress(.upArrow) { select(by: -1) }
        .onKeyPress(.escape) {
            Task { await desk.resume() }
            return .handled
        }
        .onChange(of: text) {
            isNoLink = false
            selected = nil
        }
    }

    /// Fewer beside a problem, which needs room to be explained.
    private var reviews: ArraySlice<Review> { desk.recentReviews.prefix(desk.problem == nil ? 6 : 3) }

    private var link: PullRequestLink? { PullRequestLink(text) }

    private var isOpening: Bool {
        if case .opening = desk.activity { true } else { false }
    }

    private var linkField: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                TextField("Paste a pull request link", text: $text)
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
                        .disabled(link == nil)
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

    private var recentReviews: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(reviews) { review in
                Button { open(review.id) } label: { RecentReviewRow(review: review, isSelected: review.id == selected) }
                    .buttonStyle(.pressed)
            }
        }
    }

    private func open() {
        if let link = selected ?? link { open(link) } else { isNoLink = !text.isEmpty }
    }

    /// From the field down through the reviews and back.
    private func select(by step: Int) -> KeyPress.Result {
        let ids = reviews.map(\.id)
        guard !ids.isEmpty else { return .ignored }
        let next = (selected.flatMap(ids.firstIndex) ?? -1) + step
        selected = next < 0 ? nil : ids[min(next, ids.count - 1)]
        return .handled
    }

    private func open(_ link: PullRequestLink) {
        Task { await desk.open(link) }
    }
}

private struct RecentReviewRow: View {
    let review: Review
    let isSelected: Bool

    @State private var isHovered = false

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(review.pullRequest.title)
                    .foregroundStyle(.palette(\.text))
                    .lineLimit(1)
                // The end tells two pull requests of one repository apart.
                Text(review.id.description)
                    .font(.callout)
                    .foregroundStyle(.palette(\.secondaryText))
                    .lineLimit(1)
                    .truncationMode(.head)
            }
            Spacer(minLength: 16)
            Text("^[\(review.comments.count) comment](inflect: true)")
                .font(.callout)
                .fixedSize()
                .foregroundStyle(.palette(\.secondaryText))
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
        .background(.palette(\.text).opacity(isSelected ? 0.09 : isHovered ? 0.05 : 0), in: .rect(cornerRadius: 12))
        .contentShape(.rect)
        .onHover { isHovered = $0 }
        .help("\(review.pullRequest.title)\n\(review.id.description)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// The first thing anyone sees: one field for a link, and past reviews once there are any.
struct OpeningView: View {
    @Environment(ReviewDesk.self) private var desk
    @State private var text = ""
    @FocusState private var isFieldFocused: Bool

    var body: some View {
        VStack(spacing: 28) {
            linkField
            if !desk.recentReviews.isEmpty { recentReviews }
        }
        .frame(maxWidth: 520)
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .floatingPane()
        .padding(WindowLayout.margin)
        .onAppear { isFieldFocused = true }
    }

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

            if let problem = desk.problem {
                Text(problem.reason.explanation)
                    .foregroundStyle(.palette(\.removed))
                    .padding(.horizontal, 18)
            }
        }
    }

    private var recentReviews: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(desk.recentReviews.prefix(6)) { review in
                Button { open(review.id) } label: { RecentReviewRow(review: review) }
                    .buttonStyle(.plain)
            }
        }
    }

    private func open() {
        if let link { open(link) }
    }

    private func open(_ link: PullRequestLink) {
        Task { await desk.open(link) }
    }
}

private struct RecentReviewRow: View {
    let review: Review

    @State private var isHovered = false

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(review.pullRequest.title)
                    .foregroundStyle(.palette(\.text))
                    .lineLimit(1)
                Text(review.id.description)
                    .font(.callout)
                    .foregroundStyle(.palette(\.secondaryText))
            }
            Spacer()
            Text("^[\(review.comments.count) comment](inflect: true)")
                .font(.callout)
                .foregroundStyle(.palette(\.secondaryText))
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
        .background(.palette(\.raised).opacity(isHovered ? 1 : 0), in: .rect(cornerRadius: 12))
        .contentShape(.rect)
        .onHover { isHovered = $0 }
    }
}

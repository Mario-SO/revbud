import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// A pull request to open.
struct PullRequestRow<Detail: View>: View {
    let title: String
    let isOpening: Bool
    let open: () -> Void
    @ViewBuilder let detail: Detail

    var body: some View {
        Button(action: open) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).foregroundStyle(.palette(\.text)).lineLimit(2).multilineTextAlignment(.leading)
                    detail.font(.footnote).foregroundStyle(.palette(\.secondaryText)).lineLimit(1)
                }
                Spacer(minLength: 0)
                if isOpening { ProgressView() }
            }
            .contentShape(.rect)
        }
    }
}

struct WaitingRow: View {
    let waiting: WaitingPullRequest
    let showsAuthor: Bool

    @Environment(ReviewDesk.self) private var desk

    var body: some View {
        PullRequestRow(title: waiting.title, isOpening: desk.activity == .opening(waiting.link)) {
            Task { await desk.open(waiting.link) }
        } detail: {
            HStack(spacing: 5) {
                if let checks = waiting.checks { CheckSymbol(state: checks).font(.caption) }
                Text(words).truncationMode(.middle)
                Spacer(minLength: 4)
                ChangeCount(additions: waiting.additions, deletions: waiting.deletions).fixedSize()
            }
        }
    }

    private var words: String {
        var words = [waiting.link.description]
        if showsAuthor { words.append(waiting.author) }
        if waiting.isDraft { words.append("Draft") }
        switch waiting.decision {
        case .approved: words.append("Approved")
        case .changesRequested: words.append("Changes requested")
        case .needsReview, nil: break
        }
        return words.joined(separator: " · ")
    }
}

struct RecentRow: View {
    let review: RecentReview

    @Environment(ReviewDesk.self) private var desk

    var body: some View {
        PullRequestRow(title: review.title, isOpening: desk.activity == .opening(review.id)) {
            Task { await desk.open(review.id) }
        } detail: {
            Text("\(review.id.description) · ^[\(review.commentCount) comment](inflect: true)").truncationMode(.middle)
        }
    }
}

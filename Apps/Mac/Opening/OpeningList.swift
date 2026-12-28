import Foundation
import PullRequests
import Reviews

/// What can be opened with one key: what waits on GitHub first, then what was read here before.
struct OpeningList {
    enum Section: Hashable {
        case toReview, opened, recent
    }

    let toReview: [WaitingPullRequest]
    let opened: [WaitingPullRequest]
    let recent: [RecentReview]
    /// By link, because a review may have been started of one that is waiting.
    let started: [PullRequestLink: Int]

    /// - Parameter words: Leaves only those that have all of them, in any order.
    init(waiting: WaitingList?, reviews: [RecentReview], words: String) {
        let words = words.split(separator: " ")
        func has(_ text: String...) -> Bool {
            words.allSatisfy { word in text.contains { $0.localizedStandardContains(word) } }
        }

        toReview = waiting?.toReview.filter { has($0.title, $0.link.description, $0.author) } ?? []
        opened = waiting?.opened.filter { has($0.title, $0.link.description, $0.author) } ?? []
        let listed = Set((waiting?.toReview ?? []).map(\.link) + (waiting?.opened ?? []).map(\.link))
        recent = reviews.filter { !listed.contains($0.id) && has($0.title, $0.id.description, $0.author) }
        started = Dictionary(reviews.map { ($0.id, $0.commentCount) }) { first, _ in first }
    }
}

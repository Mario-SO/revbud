import Foundation
import PullRequests

/// What can be opened with one key: what waits on GitHub first, then what was read here before.
public struct OpeningList {
    public enum Section: String, CaseIterable, Sendable {
        case toReview, opened, recent
    }

    public let toReview: [WaitingPullRequest]
    public let opened: [WaitingPullRequest]
    public let recent: [RecentReview]
    /// How many each section has when it is the one chosen.
    public let counts: [Section: Int]
    /// By link, because a review may have been started of one that is waiting.
    public let started: [PullRequestLink: Int]

    /// - Parameter words: Leaves only those that have all of them, in any order.
    public init(waiting: WaitingList?, reviews: [RecentReview], words: String = "", filter: OpeningFilter = OpeningFilter()) {
        let words = words.split(separator: " ")
        func has(_ link: PullRequestLink, _ text: String...) -> Bool {
            filter.allows(link) && words.allSatisfy { word in
                (text + [link.description]).contains { $0.localizedStandardContains(word) }
            }
        }
        func matches(_ waiting: WaitingPullRequest) -> Bool {
            !(filter.hidesDrafts && waiting.isDraft) && has(waiting.link, waiting.title, waiting.author)
        }

        let waiting = waiting ?? WaitingList()
        let toReview = waiting.toReview.filter(matches)
        let opened = waiting.opened.filter(matches)
        let all = waiting.toReview + waiting.opened
        let drafts = Set(filter.hidesDrafts ? all.filter(\.isDraft).map(\.link) : [])
        let read = reviews.filter { !drafts.contains($0.id) && has($0.id, $0.title, $0.author) }

        // Beside the others it leaves out what they have. Alone it has everything that was read.
        let listed = Set(filter.section == .recent ? [] : all.map(\.link))
        func isShown(_ section: Section) -> Bool { filter.section == nil || filter.section == section }

        self.toReview = isShown(.toReview) ? toReview : []
        self.opened = isShown(.opened) ? opened : []
        recent = isShown(.recent) ? read.filter { !listed.contains($0.id) } : []
        counts = [.toReview: toReview.count, .opened: opened.count, .recent: read.count]
        started = Dictionary(reviews.map { ($0.id, $0.commentCount) }) { first, _ in first }
    }

    public var isEmpty: Bool { toReview.isEmpty && opened.isEmpty && recent.isEmpty }

    /// Those there is something to open of, by name.
    public static func repositories(waiting: WaitingList?, reviews: [RecentReview]) -> [String] {
        let links = (waiting?.toReview ?? []).map(\.link) + (waiting?.opened ?? []).map(\.link) + reviews.map(\.id)
        let names = Dictionary(links.map { ($0.repositoryName.lowercased(), $0.repositoryName) }) { first, _ in first }
        return names.values.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }
}

/// What to leave out of the list, besides what the words do.
public struct OpeningFilter: Hashable, Sendable {
    /// Nil for all of them.
    public var section: OpeningList.Section?
    /// As `owner/repository`. Nil for all of them.
    public var repository: String?
    public var hidesDrafts: Bool

    public init(section: OpeningList.Section? = nil, repository: String? = nil, hidesDrafts: Bool = false) {
        self.section = section
        self.repository = repository
        self.hidesDrafts = hidesDrafts
    }

    /// GitHub doesn't tell `Acme/App` from `acme/app`.
    func allows(_ link: PullRequestLink) -> Bool {
        repository.map { $0.lowercased() == link.repositoryName.lowercased() } ?? true
    }
}

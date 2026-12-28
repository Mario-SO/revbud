import Fixtures
import Foundation
import PullRequests
import Reviews
import Testing

struct OpeningListTests {
    /// Of `acme/relay #482`, by ines.
    private let read = RecentReview(Review(of: .fixture()))

    private func waiting(_ repository: String, _ number: Int, isDraft: Bool = false) -> WaitingPullRequest {
        WaitingPullRequest(
            link: PullRequestLink(owner: "acme", repository: repository, number: number),
            title: "Number \(number)", author: "ines", updatedAt: .now, isDraft: isDraft
        )
    }

    @Test func showsWhatIsWaitingAndReadOnlyOnce() {
        let list = OpeningList(waiting: WaitingList(toReview: [waiting("relay", 482)]), reviews: [read])

        #expect(list.toReview.count == 1)
        #expect(list.recent.isEmpty)
        #expect(list.started[read.id] == 0)
    }

    @Test func recentAloneHasEverythingThatWasRead() {
        let list = OpeningList(
            waiting: WaitingList(toReview: [waiting("relay", 482)]), reviews: [read], filter: OpeningFilter(section: .recent)
        )

        #expect(list.toReview.isEmpty)
        #expect(list.recent == [read])
        #expect(list.counts == [.toReview: 1, .opened: 0, .recent: 1])
    }

    @Test func leavesOneRepositoryWhateverItsCase() {
        let list = OpeningList(
            waiting: WaitingList(toReview: [waiting("relay", 1), waiting("site", 2)], opened: [waiting("Relay", 3)]),
            reviews: [read], filter: OpeningFilter(repository: "Acme/Relay")
        )

        #expect(list.toReview.map(\.link.number) == [1])
        #expect(list.opened.map(\.link.number) == [3])
        #expect(list.recent == [read])
    }

    @Test(arguments: [nil, OpeningList.Section.recent])
    func aHiddenDraftIsNotAmongTheRecentOnesEither(section: OpeningList.Section?) {
        let list = OpeningList(
            waiting: WaitingList(opened: [waiting("relay", 482, isDraft: true)]), reviews: [read],
            filter: OpeningFilter(section: section, hidesDrafts: true)
        )

        #expect(list.isEmpty)
        #expect(list.counts[.recent] == 0)
    }

    @Test func wordsAndFilterWorkTogether() {
        let list = OpeningList(
            waiting: WaitingList(toReview: [waiting("relay", 1), waiting("relay", 2), waiting("site", 2)]), reviews: [],
            words: "2 ines", filter: OpeningFilter(repository: "acme/relay")
        )

        #expect(list.toReview.map(\.link) == [waiting("relay", 2).link])
        #expect(list.counts[.toReview] == 1)
    }

    @Test func namesEachRepositoryOnce() {
        let list = WaitingList(toReview: [waiting("site", 1)], opened: [waiting("Relay", 2), waiting("api", 3)])

        #expect(OpeningList.repositories(waiting: list, reviews: [read]) == ["acme/api", "acme/Relay", "acme/site"])
    }
}

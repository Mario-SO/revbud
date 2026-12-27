import Foundation
import PullRequests
import Testing

@MainActor
struct InboxTests {
    private actor Source: WaitingListSource {
        var answers: [Result<WaitingList, PullRequestProblem>]
        init(_ answers: [Result<WaitingList, PullRequestProblem>]) { self.answers = answers }
        func waitingList() async throws(PullRequestProblem) -> WaitingList { try answers.removeFirst().get() }
    }

    @Test func keepsTheListWhenThereIsNoAnswer() async {
        let link = PullRequestLink(owner: "acme", repository: "relay", number: 7)
        let list = WaitingList(toReview: [WaitingPullRequest(link: link, title: "Fix", author: "ines", updatedAt: .now)])
        let inbox = Inbox(source: Source([.success(list), .failure(.offline)]))

        await inbox.ask()
        #expect(inbox.list == list)
        await inbox.ask()
        #expect(inbox.list == list)
        #expect(inbox.problem == .offline)

        inbox.clear()
        #expect(inbox.list == nil)
        #expect(inbox.problem == nil)
    }
}

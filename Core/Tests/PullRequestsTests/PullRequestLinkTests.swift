import Foundation
import PullRequests
import Testing

struct PullRequestLinkTests {
    @Test(arguments: [
        "https://github.com/acme/relay/pull/482",
        "https://github.com/acme/relay/pull/482/files#diff-abc",
        "https://github.com/acme/relay/pull/482?w=1",
        "github.com/acme/relay/pull/482",
        "  https://www.github.com/acme/relay/pull/482\n",
        "acme/relay#482",
    ])
    func readsWhatPeoplePaste(_ text: String) {
        #expect(PullRequestLink(text) == PullRequestLink(owner: "acme", repository: "relay", number: 482))
    }

    @Test(arguments: [
        "",
        "hello",
        "https://github.com/acme/relay",
        "https://github.com/acme/relay/issues/482",
        "https://github.com/acme/relay/pull/0",
        "https://github.com/acme/relay/pull/482abc",
        "https://github.com.evil.example/acme/relay/pull/482",
        "https://github.com@evil.example/acme/relay/pull/482",
        "https://token@github.com/acme/relay/pull/482",
        "https://github.com:8080/acme/relay/pull/482",
        "https://github.com/../relay/pull/482",
        "https://github.com/acme/%2e%2e/pull/482",
        "https://github.com/acme/re%2Flay/pull/482",
    ])
    func refusesEverythingElse(_ text: String) {
        #expect(PullRequestLink(text) == nil)
    }

    @Test func rebuildsItsOwnAddress() {
        let link = PullRequestLink(owner: "acme", repository: "relay", number: 482)

        #expect(link.url == URL(string: "https://github.com/acme/relay/pull/482"))
        #expect(link.description == "acme/relay #482")
    }
}

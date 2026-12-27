import Foundation
import Testing
@testable import PullRequests

struct OpeningLinkTests {
    @Test func readsWhatTheCommandSends() throws {
        let url = try #require(URL(string: "revbud://open?pull=acme/app%237&folder=/Users/me/my%20app"))
        let link = OpeningLink(url)
        #expect(link?.pullRequest == PullRequestLink(owner: "acme", repository: "app", number: 7))
        #expect(link?.folder == "/Users/me/my app")
    }

    @Test func readsAWholeAddress() throws {
        let url = try #require(URL(string: "revbud://open?pull=https%3A%2F%2Fgithub.com%2Facme%2Fapp%2Fpull%2F7"))
        #expect(OpeningLink(url)?.pullRequest.number == 7)
        #expect(OpeningLink(url)?.folder == nil)
    }

    @Test(arguments: ["revbud://open", "revbud://post?pull=acme/app%237", "https://open?pull=acme/app%237", "revbud://open?pull=nothing"])
    func ignoresAnythingElse(address: String) throws {
        #expect(OpeningLink(try #require(URL(string: address))) == nil)
    }

    @Test(arguments: ["app", "/Users/me/../you"])
    func ignoresAFolderThatIsNone(folder: String) throws {
        let url = try #require(URL(string: "revbud://open?pull=acme/app%237&folder=\(folder)"))
        #expect(OpeningLink(url)?.folder == nil)
    }
}

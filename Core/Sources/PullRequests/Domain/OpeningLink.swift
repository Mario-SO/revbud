import Foundation

/// `revbud://open?pull=owner/repository%237&folder=/Users/me/repository`: what the `revbud`
/// command in a terminal opens the app with.
public struct OpeningLink: Hashable, Sendable {
    public let pullRequest: PullRequestLink
    /// The checkout it was asked for in.
    public let folder: String?

    public init?(_ url: URL) {
        guard
            url.scheme?.lowercased() == "revbud", url.host() == "open",
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
            let pullRequest = items.first(where: { $0.name == "pull" })?.value.flatMap(PullRequestLink.init)
        else { return nil }

        self.pullRequest = pullRequest
        // Any web page can have such a link, so a folder must at least look like one.
        folder = items.first { $0.name == "folder" }?.value.flatMap { path in
            path.hasPrefix("/") && !path.split(separator: "/").contains("..") ? path : nil
        }
    }
}

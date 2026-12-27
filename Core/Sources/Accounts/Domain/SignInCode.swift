import Foundation

/// A short code the person types on a page in their browser, so revbud never sees a password.
public struct SignInCode: Hashable, Sendable {
    public let text: String
    public let page: URL

    public init(_ text: String, page: URL) {
        self.text = text
        self.page = page
    }
}

public enum SignInProblem: Error, Hashable, Sendable {
    case refused
    case codeExpired
    case tokenRefused
    case offline
    case unexpected(String)
}

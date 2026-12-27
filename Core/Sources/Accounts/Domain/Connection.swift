import Foundation

/// Who revbud is connected as.
public struct Connection: Hashable, Sendable {
    public let name: String
    /// Where the person chooses what revbud may read.
    public let accessPage: URL

    public init(name: String, accessPage: URL) {
        self.name = name
        self.accessPage = accessPage
    }
}

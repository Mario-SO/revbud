import Foundation

/// How much of a pull request to show, kept between reviews.
enum ReadingPreference {
    static let hidesWhitespaceKey = "hidesWhitespace"
    static let showsWholeFiles = "showsWholeFiles"
    /// What others said on GitHub, under the lines it is about.
    static let showsDiscussions = "showsDiscussions"
    static let isConversationShown = "isConversationShown"
    static let conversationWidth = "conversationWidth"

    static var hidesWhitespace: Bool {
        get { UserDefaults.standard.bool(forKey: hidesWhitespaceKey) }
        set { UserDefaults.standard.set(newValue, forKey: hidesWhitespaceKey) }
    }
}

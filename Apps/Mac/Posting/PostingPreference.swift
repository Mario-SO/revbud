import Foundation

/// Whether there is a way to post at all. Without one, revbud only reads.
enum PostingPreference {
    static let isOnKey = "postsReviews"
    static let startsOn = true

    static var isOn: Bool { UserDefaults.standard.object(forKey: isOnKey) as? Bool ?? startsOn }
}

import Foundation

/// Posting is off until someone turns it on: revbud only reads unless told otherwise.
enum PostingPreference {
    static let isOnKey = "postsReviews"

    static var isOn: Bool { UserDefaults.standard.bool(forKey: isOnKey) }
}

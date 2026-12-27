import Foundation

extension URL {
    /// Where revbud keeps its files. By identifier, so that a copy with another one, such as a test
    /// build, has its own.
    static var ownSupport: URL { .applicationSupportDirectory.appending(path: Bundle.main.bundleIdentifier ?? "revbud") }
}

/// The first versions ran in a sandbox, with a folder of their own for reviews and settings.
/// None of them was public, so this can go once the public one is out.
enum EarlierVersion {
    /// Copies them the first time, and leaves the old ones where they are.
    static func bringAlong() {
        let files = FileManager.default
        guard let id = Bundle.main.bundleIdentifier, !files.fileExists(atPath: URL.ownSupport.path(percentEncoded: false)) else { return }

        let old = URL.libraryDirectory.appending(path: "Containers/\(id)/Data/Library")
        guard (try? files.copyItem(at: old.appending(path: "Application Support/Revbud"), to: .ownSupport)) != nil else { return }

        let settings = NSDictionary(contentsOf: old.appending(path: "Preferences/\(id).plist")) as? [String: Any]
        for (key, value) in settings ?? [:] where UserDefaults.standard.object(forKey: key) == nil {
            UserDefaults.standard.set(value, forKey: key)
        }
    }
}

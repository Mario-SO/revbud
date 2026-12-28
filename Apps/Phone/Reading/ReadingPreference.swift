import PullRequests
import Reading
import Reviews
import SwiftUI

/// How much of a pull request to show, kept between reviews.
enum ReadingPreference {
    static let hidesWhitespace = "hidesWhitespace"
    static let showsDiscussions = "showsDiscussions"
    /// Whether a file counts as viewed once its end has been on screen.
    static let marksViewed = "marksViewedWhileReading"
}

/// Which files the person would rather not see. Generated ones are hidden until they say otherwise,
/// as on the Mac. A file with a comment always shows.
@propertyWrapper
struct HiddenKinds: DynamicProperty {
    @AppStorage("hiddenFileKinds") private var saved = FileKind.generated.rawValue

    var wrappedValue: Set<FileKind> {
        get { Set(saved.split(separator: ",").compactMap { FileKind(rawValue: String($0)) }) }
        nonmutating set { saved = newValue.map(\.rawValue).sorted().joined(separator: ",") }
    }

    var projectedValue: Self { self }

    func shows(_ kind: FileKind) -> Binding<Bool> {
        Binding { !wrappedValue.contains(kind) } set: { isShown in
            if isShown { wrappedValue.remove(kind) } else { wrappedValue.insert(kind) }
        }
    }

    func files(in review: Review) -> [ChangedFile] {
        FileFilter(hiddenKinds: wrappedValue)
            .files(in: review.pullRequest, keeping: Set(review.comments.compactMap(\.subject.path)))
    }
}

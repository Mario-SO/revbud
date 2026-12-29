import PullRequests
import Reading
import Reviews
import SwiftUI

/// Which files the person would rather not see, kept between reviews. Generated ones are hidden
/// until they say otherwise, as on the Mac. A file with a comment always shows.
@propertyWrapper
struct FileFilterPreference: DynamicProperty {
    private static let standard = FileFilter(hiddenKinds: [.generated])

    @AppStorage("fileFilter") private var saved: String?
    @AppStorage("hidesViewedFiles") private(set) var hidesViewedFiles = false
    /// The review whose hidden files are shown for now. The next one starts filtered again.
    @AppStorage("reviewShowingHiddenFiles") private var reviewShowingAll: String?

    var wrappedValue: FileFilter {
        get { saved.flatMap { try? JSONDecoder().decode(FileFilter.self, from: Data($0.utf8)) } ?? Self.standard }
        nonmutating set {
            saved = (try? JSONEncoder().encode(newValue)).map { String(decoding: $0, as: UTF8.self) }
            reviewShowingAll = nil
        }
    }

    var projectedValue: Self { self }

    /// - Parameter done: The files that were viewed by the time they were to be hidden. One that is
    ///   viewed by scrolling through it stays, or it would go while it is being read.
    func files(in review: Review, viewedBefore done: Set<String>) -> [ChangedFile] {
        guard !isShowingAll(of: review) else { return review.pullRequest.files }
        return wrappedValue.files(
            in: review.pullRequest, keeping: Set(review.comments.compactMap(\.subject.path)),
            leavingOut: hidesViewedFiles ? done.intersection(review.viewed) : []
        )
    }

    func isShowingAll(of review: Review) -> Bool { reviewShowingAll == review.id.description }

    func showAll(_ isShowingAll: Bool, of review: Review) { reviewShowingAll = isShowingAll ? review.id.description : nil }
}

// MARK: - Switches

extension FileFilterPreference {
    var showsViewedFiles: Binding<Bool> {
        Binding { !hidesViewedFiles } set: {
            hidesViewedFiles = !$0
            reviewShowingAll = nil
        }
    }

    func shows(_ kind: FileKind) -> Binding<Bool> {
        Binding { !wrappedValue.hiddenKinds.contains(kind) } set: { isShown in
            if isShown { wrappedValue.hiddenKinds.remove(kind) } else { wrappedValue.hiddenKinds.insert(kind) }
        }
    }
}

extension FileKind {
    var label: LocalizedStringKey {
        switch self {
        case .generated: "Generated files"
        case .test: "Tests"
        case .documentation: "Documentation"
        }
    }
}

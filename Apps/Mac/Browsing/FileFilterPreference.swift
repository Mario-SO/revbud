import PullRequests
import Reading
import Reviews
import SwiftUI

/// Which files the person would rather not see, kept between reviews:
///
///     @FileFilterPreference private var filter
///     $filter.files(in: review)
///
/// Generated files are hidden until someone says otherwise, as on GitHub. The file list always
/// says how many are hidden.
@propertyWrapper
struct FileFilterPreference: DynamicProperty {
    private static let standard = FileFilter(hiddenKinds: [.generated])

    @AppStorage("fileFilter") private var saved: String?
    @AppStorage("hidesViewedFiles") private var hidesViewedFiles = false
    /// The review whose hidden files are shown for now. The next one starts filtered again.
    @AppStorage("reviewShowingHiddenFiles") private var reviewShowingAll: String?

    var wrappedValue: FileFilter {
        get {
            saved.flatMap { try? JSONDecoder().decode(FileFilter.self, from: Data($0.utf8)) } ?? Self.standard
        }
        nonmutating set {
            saved = (try? JSONEncoder().encode(newValue)).map { String(decoding: $0, as: UTF8.self) }
            reviewShowingAll = nil
        }
    }

    var projectedValue: Self { self }
}

extension FileFilterPreference {
    /// The files to show, in the diff and in the list.
    func files(in review: Review) -> [ChangedFile] {
        isShowingAll(of: review) ? review.pullRequest.files : unhiddenFiles(in: review)
    }

    /// The files that count towards the progress: all that aren't hidden for what they are, and
    /// the viewed ones even when those are out of sight.
    func filesToView(in review: Review) -> [ChangedFile] {
        isShowingAll(of: review) ? review.pullRequest.files : filesOfInterest(in: review)
    }

    /// How many files the filter is about, whether or not they are shown for now.
    func hiddenFileCount(in review: Review) -> Int {
        review.pullRequest.files.count - unhiddenFiles(in: review).count
    }

    func isShowingAll(of review: Review) -> Bool { reviewShowingAll == review.id.description }

    func showAll(_ isShowingAll: Bool, of review: Review) {
        reviewShowingAll = isShowingAll ? review.id.description : nil
    }

    private func filesOfInterest(in review: Review) -> [ChangedFile] {
        let (shown, kept) = (shownPaths(in: review), review.pathsWithComments)
        return review.pullRequest.files.filter { shown.contains($0.path) || kept.contains($0.path) }
    }

    /// The diff, the list and the lines around it all ask this after every change, and finding out
    /// what a file is for takes reading how it starts. So the last answer is kept.
    private func shownPaths(in review: Review) -> Set<String> {
        let question = Question(filter: saved, repository: review.id.repositoryName, files: review.pullRequest.files)
        if let known = Self.known, known.question == question { return known.paths }

        let paths = Set(wrappedValue.files(in: review.pullRequest).map(\.path))
        Self.known = (question, paths)
        return paths
    }

    private struct Question: Equatable {
        let filter: String?
        let repository: String
        let files: [ChangedFile]
    }

    private static var known: (question: Question, paths: Set<String>)?

    private func unhiddenFiles(in review: Review) -> [ChangedFile] {
        let files = filesOfInterest(in: review)
        guard hidesViewedFiles else { return files }

        let kept = review.pathsWithComments
        return files.filter { !review.hasViewed($0) || kept.contains($0.path) }
    }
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
            if isShown {
                wrappedValue.hiddenKinds.remove(kind)
            } else {
                wrappedValue.hiddenKinds.insert(kind)
            }
        }
    }
}

extension FileKind {
    var label: LocalizedStringKey {
        switch self {
        case .generated: "Generated"
        case .test: "Tests"
        case .documentation: "Documentation"
        }
    }
}

private extension Review {
    var pathsWithComments: Set<String> { Set(comments.compactMap(\.subject.path)) }
}

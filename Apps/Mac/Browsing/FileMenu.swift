import PullRequests
import Reading
import SwiftUI

/// What the pointer can do with a file besides showing it, in the list and in the diff.
struct FileMenu: View {
    let file: ChangedFile
    let isViewed: Bool
    /// The pane it was asked for in. The list has none, and means the one being read.
    var pane: ReadingPane?

    @Environment(Reader.self) private var reader
    @Environment(ReadingSession.self) private var session
    @FileFilterPreference private var filter

    var body: some View {
        Button("Open to the Right", systemImage: "rectangle.split.2x1") {
            reader.split(pane, towards: .right, showing: file.path)
        }
        Button("Open Below", systemImage: "rectangle.split.1x2") {
            reader.split(pane, towards: .down, showing: file.path)
        }
        Divider()
        Button(isViewed ? "Mark as Not Viewed" : "Mark as Viewed", systemImage: "checkmark.circle") {
            session.toggleViewed(file)
        }
        Button("Copy Path", systemImage: "document.on.document") { file.path.copy() }
        Divider()
        Button("Comment on File…", systemImage: "text.bubble") { session.comment(on: file, in: pane ?? reader.focusedPane) }
        if file.change != .removed {
            Button("Open in Your Editor", systemImage: "arrow.up.forward.app") { session.openInEditor(file.path) }
        }
        Divider()
        ProjectHiding(path: file.path) { hide in
            // A file with a comment always shows, so hiding it would seem to do nothing.
            Button("Hide This File", systemImage: "eye.slash") { hide(file.path) }
                .disabled(session.desk.review?.comments(in: file).isEmpty == false)
            if let folder = file.folder {
                Button("Hide the Folder “\(folder)”", systemImage: "folder") { hide(folder + "/") }
            }
        }
        Button("Hide “\(file.patternForSimilarFiles)” in Every Project", systemImage: "eye.slash") {
            filter.hide(file.patternForSimilarFiles)
        }
    }
}

struct FolderMenu: View {
    let folder: FileTree.Folder
    let isViewed: Bool

    @Environment(ReadingSession.self) private var session

    var body: some View {
        Button(isViewed ? "Mark Folder as Not Viewed" : "Mark Folder as Viewed", systemImage: "checkmark.circle") {
            session.mark(Set(folder.filePaths), asViewed: !isViewed)
        }
        Button("Copy Path", systemImage: "document.on.document") { folder.path.copy() }
        Divider()
        ProjectHiding(path: folder.path + "/") { hide in
            Button("Hide This Folder", systemImage: "eye.slash") { hide(folder.path + "/") }
        }
    }
}

/// Ways to hide a path in every pull request of this project. When the path is hidden already,
/// and only shown for now, there is one way to bring it back instead.
private struct ProjectHiding<Buttons: View>: View {
    let path: String
    @ViewBuilder let buttons: (_ hide: @escaping (String) -> Void) -> Buttons

    @Environment(Reader.self) private var reader
    @FileFilterPreference private var filter

    var body: some View {
        let project = reader.pullRequest.link.repositoryName

        if let hidden = filter.hiddenPaths.reason(for: path, in: project) {
            Button("Stop Hiding “\(hidden)”", systemImage: "eye") { filter.hiddenPaths.stopHiding(hidden, in: project) }
        } else {
            buttons { filter.hiddenPaths.hide($0, in: project) }
        }
    }
}

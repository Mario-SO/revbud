import DesignSystem
import PullRequests
import Reading
import Reviews
import SwiftUI

/// Which files the map and the code show. It says how many there are of each kind, to know what
/// a switch would do.
struct FilterMenu: View {
    let session: ReadingSession
    let review: Review

    @FileFilterPreference private var filter
    /// Finding out what a file is for takes reading how it starts, so it is done once.
    @State private var counts: [FileKind: Int] = [:]

    var body: some View {
        let project = review.id.repositoryName
        let isHiding = session.reader.files.count < review.pullRequest.files.count
        let isShowingAll = $filter.isShowingAll(of: review)
        let (paths, patterns) = (filter.hiddenPaths[project], filter.hiddenPatterns)

        Menu {
            Section("Files to show") {
                ForEach(FileKind.allCases.filter { counts[$0] != nil }, id: \.self) { kind in
                    choice(kind.label, count: counts[kind, default: 0], isOn: $filter.shows(kind))
                }
                choice("Viewed", count: review.pullRequest.files.count(where: review.hasViewed), isOn: $filter.showsViewedFiles)
            }
            .menuActionDismissBehavior(.disabled)
            if !paths.isEmpty || !patterns.isEmpty {
                Menu("Hidden by name", systemImage: "eye.slash") {
                    if !paths.isEmpty {
                        Section("In this project") {
                            ForEach(paths, id: \.self) { path in
                                Button("Show “\(path)”", systemImage: "eye") { filter.hiddenPaths.stopHiding(path, in: project) }
                            }
                        }
                    }
                    if !patterns.isEmpty {
                        Section("In every project") {
                            ForEach(patterns, id: \.self) { pattern in
                                Button("Show “\(pattern)”", systemImage: "eye") { filter.hiddenPatterns.removeAll { $0 == pattern } }
                            }
                        }
                    }
                }
            }
            if isHiding || isShowingAll {
                Button(isShowingAll ? "Hide them again" : "Show every file for now", systemImage: isShowingAll ? "eye.slash" : "eye") {
                    $filter.showAll(!isShowingAll, of: review)
                }
            }
        } label: {
            Image(systemName: isHiding ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease")
                .font(.system(size: isHiding ? 20 : 16, weight: .semibold))
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .menuOrder(.fixed)
        .buttonStyle(.pressed)
        .accessibilityLabel("Files to show")
        .task(id: review.pullRequest.head) { counts = FileKind.counts(in: review.pullRequest.files) }
    }

    private func choice(_ title: LocalizedStringKey, count: Int, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Text(title)
            Text("^[\(count) file](inflect: true)")
        }
    }
}

/// What a long press on a file offers.
struct FileMenu: View {
    let session: ReadingSession
    let review: Review
    let file: ChangedFile

    @FileFilterPreference private var filter

    var body: some View {
        let project = review.id.repositoryName
        let isViewed = review.hasViewed(file)

        Button(isViewed ? "Mark as not viewed" : "Mark as viewed", systemImage: isViewed ? "circle" : "checkmark.circle") {
            session.desk.mark([file.path], asViewed: !isViewed)
        }
        if let hidden = filter.hiddenPaths.reason(for: file.path, in: project) {
            // It is here because every file is shown for now.
            Button("Stop hiding “\(hidden)”", systemImage: "eye") { filter.hiddenPaths.stopHiding(hidden, in: project) }
        } else {
            Section {
                // A file with a comment always shows, so hiding it would seem to do nothing.
                Button("Hide this file", systemImage: "eye.slash") { filter.hiddenPaths.hide(file.path, in: project) }
                    .disabled(!review.comments(in: file).isEmpty)
                if let folder = file.folder {
                    Button("Hide the folder “\(folder)”", systemImage: "folder") { filter.hiddenPaths.hide(folder + "/", in: project) }
                }
                Button("Hide “\(file.patternForSimilarFiles)” in every project", systemImage: "eye.slash") {
                    filter.hide(file.patternForSimilarFiles)
                }
            }
        }
    }
}

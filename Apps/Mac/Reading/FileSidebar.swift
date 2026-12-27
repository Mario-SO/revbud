import Appearance
import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// What is being reviewed, then every file by folder. It has no background of its own: it lies
/// on the window's surface.
struct FileSidebar: View {
    let review: Review
    /// The file at the top of the diff.
    let path: String?
    let show: (ChangedFile) -> Void

    @Environment(Markup.self) private var markup

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 1) {
                summary.padding(.horizontal, 10)

                ForEach(folders, id: \.files.first?.path) { folder in
                    Text(folder.name)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.palette(\.secondaryText))
                        .lineLimit(1)
                        .truncationMode(.head)
                        .padding(.horizontal, 10)
                        .padding(.top, 12)
                        .padding(.bottom, 3)

                    ForEach(folder.files) { file in
                        Button { show(file) } label: {
                            FileRow(
                                file: file,
                                numbers: review.comments(in: file).map { markup.number(of: $0, in: review) },
                                isSelected: file.path == path
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(WindowLayout.margin)
        }
        .scrollIndicators(.never)
    }

    private var summary: some View {
        let files = review.pullRequest.files

        return VStack(alignment: .leading, spacing: 4) {
            Text(review.pullRequest.title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.palette(\.text))
                .fixedSize(horizontal: false, vertical: true)
            Text(review.id.description)
            HStack {
                Text("^[\(files.count) file](inflect: true)")
                Spacer()
                ChangeCount(
                    additions: files.map(\.additions).reduce(0, +),
                    deletions: files.map(\.deletions).reduce(0, +)
                )
            }
            .padding(.top, 12)
        }
        .font(.system(size: 12))
        .foregroundStyle(.palette(\.secondaryText))
    }

    /// Neighbouring files in the same folder. Order is GitHub's, so it matches the diff.
    private var folders: [(name: String, files: [ChangedFile])] {
        review.pullRequest.files.reduce(into: []) { folders, file in
            let name = file.folder ?? "Top level"
            if folders.last?.name == name {
                folders[folders.count - 1].files.append(file)
            } else {
                folders.append((name, [file]))
            }
        }
    }
}

private struct FileRow: View {
    let file: ChangedFile
    let numbers: [Int]
    let isSelected: Bool

    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 4) {
            Text(file.name)
                .foregroundStyle(.palette(\.text))
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 4)
            ForEach(numbers.prefix(3), id: \.self) { CommentNumber($0) }
            ChangeCount(additions: file.additions, deletions: file.deletions)
        }
        .font(.system(size: 13))
        .padding(.horizontal, 10)
        .frame(height: 28)
        .background { if isSelected { RaisedCapsule() } else if isHovered { hover } }
        .contentShape(.capsule)
        .onHover { isHovered = $0 }
        .help(file.path)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var hover: some View {
        Capsule().fill(.palette(\.text).opacity(0.05))
    }
}

/// The selection: lifted off the surface like the pane is, and never coloured.
private struct RaisedCapsule: View {
    @Environment(\.palette) private var palette

    var body: some View {
        Capsule()
            .fill(.palette(\.raised))
            .strokeBorder(.palette(\.text).opacity(palette.isDark ? 0.10 : 0.07))
            .shadow(color: .black.opacity(palette.isDark ? 0.3 : 0.12), radius: 2.5, y: 1)
    }
}

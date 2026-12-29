import DesignSystem
import PullRequests
import Reading
import Reviews
import SwiftUI

/// The files whose name has the letters someone typed, the best find first.
struct FoundFiles: View {
    let session: ReadingSession
    let review: Review
    let query: String

    var body: some View {
        let files = Self.files(in: session.reader.files, matching: query)
        let hidden = review.pullRequest.files.count - session.reader.files.count

        ScrollView {
            LazyVStack(spacing: 2) {
                ForEach(files) { file in
                    Button { session.show(file.path) } label: { row(file) }
                        .buttonStyle(.pressed)
                        .contextMenu { FileMenu(session: session, review: review, file: file) }
                }
                if files.isEmpty {
                    VStack(spacing: 4) {
                        Text("No file has a name like that").font(.subheadline.weight(.medium))
                        // Or it would seem not to be in the pull request at all.
                        if hidden > 0 { Text("^[\(hidden) hidden file](inflect: true) not searched").font(.footnote) }
                    }
                    .foregroundStyle(.palette(\.secondaryText))
                    .padding(.top, 40)
                }
            }
        }
        .scrollDismissesKeyboard(.immediately)
        // The bar stays where it is when the keyboard comes, and lies under it.
        .contentMargins(.bottom, 340, for: .scrollContent)
    }

    static func files(in files: [ChangedFile], matching query: String) -> [ChangedFile] {
        FuzzyPattern(query).ranked(files) { FuzzyText(path: $0.path) }.map(\.item)
    }

    private func row(_ file: ChangedFile) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(file.name).font(.subheadline.weight(.medium)).truncationMode(.middle)
                Text(file.folder ?? review.id.repository)
                    .font(.caption).foregroundStyle(.palette(\.secondaryText)).truncationMode(.head)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
            if review.hasViewed(file) {
                Image(systemName: "checkmark").font(.caption.weight(.semibold)).foregroundStyle(.palette(\.secondaryText)).accessibilityLabel("Viewed")
            }
            ChangeCount(additions: file.additions, deletions: file.deletions)
        }
        .padding(.horizontal, 10)
        .frame(minHeight: 48)
        .contentShape(.rect)
    }
}

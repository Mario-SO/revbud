import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// The pull request at a glance: what changed, what was said, and the prompt.
struct ReviewScreen: View {
    let review: Review

    @Environment(ReviewDesk.self) private var desk

    var body: some View {
        List {
            Group {
                ReviewNotices(review: review)

                Section {
                    ForEach(review.pullRequest.files) { file in
                        NavigationLink(value: Screen.file(file.path)) {
                            FileRow(file: file, numbers: review.comments(in: file).map(review.number(of:)))
                        }
                    }
                } header: {
                    Text("^[\(review.pullRequest.files.count) file](inflect: true)")
                }

                if !review.comments.isEmpty {
                    Section("Comments") {
                        ForEach(review.comments) { comment in
                            let row = CommentRow(comment: comment, number: review.number(of: comment))
                            // A comment on the whole pull request has no code to go to.
                            if let path = comment.subject.path {
                                NavigationLink(value: Screen.file(path)) { row }
                            } else {
                                row
                            }
                        }
                        .onDelete { $0.map { review.comments[$0].id }.forEach(desk.remove) }
                    }
                }
            }
            .raisedRows()
        }
        .onSurface()
        .navigationTitle(review.pullRequest.title)
        .navigationSubtitle(review.id.description)
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await desk.lookAgain() }
        .safeAreaBar(edge: .bottom) { PromptBar(review: review) }
    }
}

private struct FileRow: View {
    let file: ChangedFile
    let numbers: [Int]

    var body: some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 2) {
                Text(file.name).lineLimit(1).truncationMode(.middle)
                if let folder = file.folder {
                    Text(folder)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.head)
                }
            }
            Spacer(minLength: 4)
            ForEach(numbers.prefix(3), id: \.self) { CommentNumber($0) }
            ChangeCount(additions: file.additions, deletions: file.deletions)
        }
    }
}

private struct CommentRow: View {
    let comment: Comment
    let number: Int

    @Environment(ReviewDesk.self) private var desk

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            CommentNumber(number)
            VStack(alignment: .leading, spacing: 3) {
                Text(comment.text).lineLimit(3)
                if let outcome = desk.secondPass?.outcomes[comment.id] {
                    Text(outcome.label).font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
    }
}

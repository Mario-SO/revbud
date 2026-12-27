import DesignSystem
import PullRequests
import Reviews
import SwiftUI

struct FileSidebar: View {
    let review: Review
    @Binding var path: String?

    @Environment(ReviewDesk.self) private var desk
    @Environment(Markup.self) private var markup

    var body: some View {
        List(review.pullRequest.files, selection: $path) { file in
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
                ForEach(review.comments(in: file).prefix(3)) { CommentNumber(markup.number(of: $0, in: review)) }
                ChangeCount(additions: file.additions, deletions: file.deletions)
            }
        }
        .onSurface()
        .navigationTitle(review.pullRequest.title)
        .navigationSubtitle(review.id.description)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Open another", systemImage: "tray") { desk.close() }
                .keyboardShortcut("o")
        }
    }
}

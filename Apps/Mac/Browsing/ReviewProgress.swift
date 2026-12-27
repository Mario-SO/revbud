import DesignSystem
import PullRequests
import Reading
import Reviews
import SwiftUI

/// The pull request, and how much of it has been viewed.
struct ReviewProgress: View {
    let review: Review

    @FileFilterPreference private var filter

    var body: some View {
        let files = $filter.filesToView(in: review)
        let viewed = files.count(where: review.hasViewed)

        VStack(alignment: .leading, spacing: 3) {
            Text(review.pullRequest.title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.palette(\.text))
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
                .help(review.pullRequest.title)
            Text(review.id.description)
                .lineLimit(1)
                .truncationMode(.head)
                .help(review.id.description)

            // Big numbers in a narrow sidebar: first the word goes, then how much changed.
            ViewThatFits(in: .horizontal) {
                counts(files.isEmpty ? "Nothing to view" : "\(viewed) of \(files.count) viewed", hasChanges: true)
                counts(files.isEmpty ? "Nothing to view" : "\(viewed) of \(files.count)", hasChanges: true)
                counts(files.isEmpty ? "Nothing to view" : "\(viewed) of \(files.count) viewed", hasChanges: false)
            }
            .lineLimit(1)
            .padding(.top, 10)

            bar(files.isEmpty ? 0 : Double(viewed) / Double(files.count))
                .padding(.top, 2)
        }
        .font(.system(size: 12))
        .foregroundStyle(.palette(\.secondaryText))
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func counts(_ viewed: LocalizedStringKey, hasChanges: Bool) -> some View {
        HStack(spacing: 0) {
            Text(viewed).monospacedDigit()
            Spacer(minLength: 8)
            if hasChanges {
                ChangeCount(additions: review.pullRequest.additions, deletions: review.pullRequest.deletions)
            }
        }
    }

    private func bar(_ share: Double) -> some View {
        Capsule()
            .fill(.palette(\.text).opacity(0.1))
            .overlay {
                GeometryReader { track in
                    Capsule()
                        .fill(.palette(\.secondaryText))
                        .frame(width: track.size.width * share)
                }
            }
            .clipShape(.capsule)
            .frame(height: 3)
            .accessibilityHidden(true)
    }
}

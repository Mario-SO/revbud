import DesignSystem
import PullRequests
import SwiftUI

/// Where a file starts, and whether the reviewer is done with it.
struct FileHeaderRow: View {
    let file: ChangedFile
    let isViewed: Bool
    /// While a comment about all of it is being written.
    let isMarked: Bool
    let setViewed: (Bool) -> Void

    /// Every header is as tall as this one.
    static let sample = FileHeaderRow(
        file: ChangedFile(path: "a/b", additions: 1, deletions: 1, content: .unavailable), isViewed: true, isMarked: false
    ) { _ in }

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(file.name)
                    .font(.headline)
                    .foregroundStyle(.palette(\.text))
                    .truncationMode(.middle)
                Text(file.folder ?? " ")
                    .font(.caption)
                    .foregroundStyle(.palette(\.secondaryText))
                    .truncationMode(.head)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
            ChangeCount(additions: file.additions, deletions: file.deletions)
            Button { setViewed(!isViewed) } label: {
                Image(systemName: isViewed ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(.palette(isViewed ? \.text : \.secondaryText))
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.pressed)
            .accessibilityLabel(isViewed ? "Viewed" : "Not viewed")
        }
        .padding(.leading, 16)
        .padding(.trailing, 6)
        .padding(.top, 14)
        .padding(.bottom, 4)
        .background { if isMarked { Rectangle().fill(.palette(\.pen)).opacity(0.17) } }
    }
}

/// Lines the diff leaves out. A tap shows them.
struct GapRow: View {
    let gap: Gap
    let gutter: CGFloat

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .semibold)).frame(width: gutter - 6)
            Text(gap.label).truncationMode(.tail)
            Spacer(minLength: 0)
        }
        .font(.system(size: 11.5, design: gap.context == nil ? .default : .monospaced))
        .lineLimit(1)
        .foregroundStyle(.palette(\.secondaryText))
        .padding(.trailing, 12)
        .frame(height: CodePaper.gapHeight)
        .background(.palette(\.raised).opacity(0.6))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Shows the lines in between")
    }
}

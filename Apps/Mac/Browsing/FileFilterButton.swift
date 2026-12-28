import DesignSystem
import PullRequests
import Reading
import Reviews
import SwiftUI

/// Opens the choice of which files to show.
struct FileFilterButton: View {
    let review: Review

    @FileFilterPreference private var filter
    @State private var isOpen = false

    var body: some View {
        QuietButton("Choose which files to show", systemImage: isFiltering ? "\(symbol).fill" : symbol) { isOpen.toggle() }
            .popover(isPresented: $isOpen, arrowEdge: .bottom) { FileFilterChoices(review: review) }
    }

    private let symbol = "line.3.horizontal.decrease.circle"

    private var isFiltering: Bool {
        $filter.hiddenFileCount(in: review) > 0 && !$filter.isShowingAll(of: review)
    }
}

private struct FileFilterChoices: View {
    let review: Review

    @FileFilterPreference private var filter
    @Environment(\.openSettings) private var openSettings
    @Environment(\.dismiss) private var dismiss
    @AppStorage(SettingsPane.key) private var settingsPane = SettingsPane.gitHub

    var body: some View {
        let counts = FileKind.counts(in: review.pullRequest.files)
        let patternCount = filter.hiddenPatterns.count
        let pathCount = filter.hiddenPaths[review.id.repositoryName].count

        VStack(alignment: .leading, spacing: 0) {
            Text("Files to show")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.palette(\.secondaryText))
                .padding(.bottom, 6)

            ForEach(FileKind.allCases, id: \.self) { kind in
                choice(kind.label, count: counts[kind, default: 0], isOn: $filter.shows(kind))
            }
            choice("Viewed", count: review.pullRequest.files.count(where: review.hasViewed), isOn: $filter.showsViewedFiles)

            Divider().padding(.vertical, 8)

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    if patternCount + pathCount == 0 { Text("Nothing hidden by name") }
                    if pathCount > 0 { Text("\(pathCount) hidden in this project") }
                    if patternCount > 0 { Text("^[\(patternCount) pattern](inflect: true) everywhere") }
                }
                .font(.system(size: 12).monospacedDigit())
                .foregroundStyle(.palette(\.secondaryText))
                Spacer()
                Button("Edit…") {
                    dismiss()
                    settingsPane = .files
                    openSettings()
                }
            }
        }
        .font(.system(size: 13))
        .padding(14)
        .frame(width: 248)
    }

    private func choice(_ title: LocalizedStringKey, count: Int, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            HStack {
                Text(title)
                Spacer()
                Text(count, format: .number)
                    .monospacedDigit()
                    .foregroundStyle(.palette(\.secondaryText))
            }
        }
        .toggleStyle(.switch)
        .controlSize(.mini)
        .frame(height: 26)
    }
}

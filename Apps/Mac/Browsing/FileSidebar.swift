import DesignSystem
import Reading
import Reviews
import SwiftUI

/// What is being reviewed, how far along it is, and every file to go to. It has no background
/// of its own: it lies on the window's surface.
struct FileSidebar: View {
    /// Where the keyboard is, when it is in the sidebar.
    enum Place: Hashable {
        case search, list
    }

    let review: Review

    @Environment(Reader.self) private var reader
    @State private var search = ""
    @FocusState private var place: Place?

    var body: some View {
        VStack(spacing: 0) {
            ReviewProgress(review: review)
                .padding(.horizontal, WindowLayout.margin + FileRowLayout.inset)
                .padding(.bottom, 12)

            HStack(spacing: 4) {
                FileSearchField(text: $search, place: $place)
                FileFilterButton(review: review)
            }
            .padding(.horizontal, WindowLayout.margin)
            .padding(.bottom, 6)

            FileList(review: review, search: search, place: $place)

            HStack(spacing: 4) {
                SettingsButton()
                HiddenFilesLine(review: review)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(WindowLayout.margin)
        }
        .onChange(of: reader.isInFileList, initial: true) { _, isInFileList in
            if isInFileList { place = place ?? .list } else { place = nil }
        }
        .onChange(of: place) { _, place in
            reader.isInFileList = place != nil
        }
    }
}

/// Says that something is missing from the list, always, and shows it for this review.
private struct HiddenFilesLine: View {
    let review: Review

    @FileFilterPreference private var filter

    var body: some View {
        let count = $filter.hiddenFileCount(in: review)
        let isShowingAll = $filter.isShowingAll(of: review)

        if count > 0 {
            HStack(spacing: 6) {
                Text(isShowingAll ? "^[\(count) more file](inflect: true)" : "^[\(count) file](inflect: true) hidden")
                    .foregroundStyle(.palette(\.secondaryText))
                    .lineLimit(1)
                Button(isShowingAll ? "Hide" : "Show") { $filter.showAll(!isShowingAll, of: review) }
                    .buttonStyle(TextButtonStyle())
                    .help(isShowingAll ? "Hide them again" : "Show them in this review only")
            }
            .font(.system(size: 12).monospacedDigit())
        }
    }
}

/// A word in a line of text that can be pressed.
private struct TextButtonStyle: ButtonStyle {
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(.medium)
            .foregroundStyle(.palette(\.text))
            .padding(.horizontal, 6)
            .frame(height: 22)
            .background(
                .palette(\.text).opacity(configuration.isPressed ? 0.14 : isHovered ? 0.08 : 0), in: .rect(cornerRadius: 6)
            )
            .contentShape(.rect)
            .onHover { isHovered = $0 }
    }
}

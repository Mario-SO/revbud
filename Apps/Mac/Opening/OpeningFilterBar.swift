import DesignSystem
import Reviews
import SwiftUI

/// Under the field: which list to show, and of which repository.
struct OpeningFilterBar: View {
    @Binding var section: OpeningList.Section?
    @Binding var repository: String?
    @Binding var hidesDrafts: Bool
    /// Nil when there is only one list, which leaves nothing to choose.
    let counts: [OpeningList.Section: Int]?
    let repositories: [String]

    var body: some View {
        HStack(spacing: 2) {
            if let counts {
                SectionButton(title: "All", count: nil, key: "1", isChosen: section == nil) { section = nil }
                SectionButton(title: "To review", count: counts[.toReview], key: "2", isChosen: section == .toReview) { section = .toReview }
                SectionButton(title: "Yours", count: counts[.opened], key: "3", isChosen: section == .opened) { section = .opened }
                SectionButton(title: "Recent", count: counts[.recent], key: "4", isChosen: section == .recent) { section = .recent }
            }
            Spacer(minLength: 12)
            if let repository {
                Button { self.repository = nil } label: {
                    HStack(spacing: 5) {
                        // The end tells two repositories of one owner apart.
                        Text(repository).lineLimit(1).truncationMode(.head)
                        Image(systemName: "xmark").imageScale(.small).accessibilityHidden(true)
                    }
                }
                .buttonStyle(WordButtonStyle())
                .focusable(false)
                .help("Show every repository")
                .accessibilityLabel("Only \(repository). Show every repository.")
            }
            choices
        }
        .padding(.horizontal, 8)
    }

    private var choices: some View {
        Menu {
            Picker("Repository", selection: $repository) {
                Text("All repositories").tag(String?.none)
                ForEach(repositories, id: \.self) { Text($0).tag(String?.some($0)) }
            }
            .pickerStyle(.inline)
            if counts != nil {
                Divider()
                Toggle("Hide drafts", isOn: $hidesDrafts)
            }
        } label: {
            Label("Filter pull requests", systemImage: isFiltering ? "\(symbol).fill" : symbol)
        }
        .menuStyle(.quiet)
        .focusable(false)
        .help("Filter pull requests")
    }

    private let symbol = "line.3.horizontal.decrease.circle"

    private var isFiltering: Bool { repository != nil || (counts != nil && hidesDrafts) }
}

/// One of the lists, with how many it has.
private struct SectionButton: View {
    let title: LocalizedStringKey
    let count: Int?
    /// Pressed with Command, because digits alone are for the field.
    let key: Character
    let isChosen: Bool
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(title).foregroundStyle(.palette(isChosen || isHovered ? \.text : \.secondaryText))
                if let count {
                    Text(count, format: .number).monospacedDigit().foregroundStyle(.palette(\.secondaryText)).opacity(0.8)
                }
            }
            .font(.system(size: 12, weight: .medium))
            .fixedSize()
            .padding(.horizontal, 10)
            .frame(height: 26)
            .background(.palette(\.text).opacity(isChosen ? 0.1 : isHovered ? 0.05 : 0), in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.pressed)
        .focusable(false)
        .keyboardShortcut(shortcut)
        .onHover { isHovered = $0 }
        .help("\(Text(title)) \(shortcut.text)")
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private var shortcut: KeyboardShortcut { KeyboardShortcut(KeyEquivalent(key)) }
}

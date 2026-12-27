import DesignSystem
import PullRequests
import Reading
import SwiftUI

/// A file's name and what happened to it. It sticks to the top while its lines scroll by.
struct FileHeader: View {
    let file: ChangedFile
    let pane: ReadingPane
    let isFolded: Bool
    let isViewed: Bool

    @Environment(ReadingSession.self) private var session
    @Environment(Reader.self) private var reader
    @Environment(\.headerInset) private var headerInset
    @Environment(\.headerTrailingInset) private var trailingInset
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var isHovered = false
    /// Whether it is at the top of the pane, under the window's controls.
    @State private var isAtTop = false

    var body: some View {
        // The name comes first. As the pane gets narrow the rest goes, the least useful before.
        ViewThatFits(in: .horizontal) {
            row(name: 150, isCounted: true, viewed: "Viewed")
            row(name: 110, isCounted: true, viewed: "")
            row(name: 80, isCounted: false, viewed: "")
            row(name: 0, isCounted: false, viewed: nil)
        }
        .padding(.leading, isAtTop ? max(10, headerInset) : 10)
        .padding(.trailing, max(10, trailingInset))
        .frame(height: WindowLayout.headerHeight)
        .background(.palette(\.background))
        .onGeometryChange(for: Bool.self) { [reach = WindowLayout.headerHeight - 5] in
            $0.frame(in: .scrollView).minY < reach
        } action: {
            isAtTop = $0
        }
        .onHover { isHovered = $0 }
        .contextMenu { FileMenu(file: file, isViewed: isViewed, pane: pane) }
        .overlay(alignment: .bottom) { Divider() }
        .accessibilityAction(named: "Copy path", copyPath)
    }

    /// - Parameters:
    ///   - width: What the name must have for this row to be the one.
    ///   - viewed: The words beside the box, or nil to leave out the box as well.
    private func row(name width: CGFloat, isCounted: Bool, viewed: LocalizedStringKey?) -> some View {
        HStack(spacing: 8) {
            Button(action: fold) { title(width).contentShape(.rect) }
                .buttonStyle(.pressed)
                // Not disabled, which would dim the name.
                .allowsHitTesting(pane.content == .everything)
                .help(isFolded ? "Unfold \(file.path)" : "Fold \(file.path)")
                .layoutPriority(1)

            if isCounted {
                ChangeCount(additions: file.additions, deletions: file.deletions)
                    .fixedSize()
                    .layoutPriority(2)
            }
            // The button takes no room of its own: it shows where some is left.
            Color.clear
                .frame(maxWidth: .infinity)
                .overlay(alignment: .leading) {
                    ViewThatFits(in: .horizontal) {
                        QuietButton("Copy path", systemImage: "square.on.square", action: copyPath)
                            .opacity(isHovered ? 1 : 0)
                        Color.clear.frame(width: 0)
                    }
                }
            if let viewed {
                ViewedButton(words: viewed, isViewed: isViewed) { session.toggleViewed(file) }.layoutPriority(2)
            }
        }
    }

    private func title(_ width: CGFloat) -> some View {
        HStack(spacing: 6) {
            if pane.content == .everything {
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.palette(\.secondaryText))
                    .rotationEffect(.degrees(isFolded ? 0 : 90))
                    .frame(width: 12)
            }
            FileIcon(path: file.path)
            path.frame(minWidth: 0, idealWidth: width)
        }
    }

    private func copyPath() { file.path.copy() }

    private func fold() {
        withAnimation(reducesMotion ? nil : .smooth(duration: 0.16)) { reader.fold([file.path], !isFolded) }
    }

    /// The name stands out from the folder it is in. The folder goes when only a sliver of it
    /// would be left, and then the name is cut in the middle, because files that go together often
    /// start or end the same.
    private var path: some View {
        ViewThatFits(in: .horizontal) {
            if let folder = file.folder {
                HStack(spacing: 0) {
                    Text(folder + "/")
                        .foregroundStyle(.palette(\.secondaryText))
                        .truncationMode(.head)
                        .frame(minWidth: 0, idealWidth: 48)
                    name.fixedSize()
                }
            }
            name.truncationMode(.middle)
        }
        .font(.system(size: 12, design: .monospaced))
        .lineLimit(1)
    }

    private var name: some View { Text(file.name).foregroundStyle(.palette(\.text)) }
}

private struct ViewedButton: View {
    let words: LocalizedStringKey
    let isViewed: Bool
    let toggle: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 5) {
                Image(systemName: isViewed ? "checkmark.square.fill" : "square")
                if words != "" { Text(words) }
            }
            .font(.system(size: 11.5))
            .foregroundStyle(.palette(isViewed || isHovered ? \.text : \.secondaryText))
            .padding(.horizontal, 7)
            .frame(height: 24)
            .background(.palette(\.text).opacity(isHovered ? 0.08 : 0), in: .rect(cornerRadius: 7))
            .contentShape(.rect)
        }
        .buttonStyle(.pressed)
        .fixedSize()
        .onHover { isHovered = $0 }
        .help(isViewed ? "Mark as not viewed (m)" : "Mark as viewed (m)")
        .accessibilityLabel("Viewed")
        .accessibilityAddTraits(isViewed ? .isSelected : [])
    }
}

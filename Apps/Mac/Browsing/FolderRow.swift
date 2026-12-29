import DesignSystem
import Reading
import SwiftUI

struct FolderRow: View {
    let folder: FileTree.Folder
    let isOpen: Bool
    /// The comments nobody would see while the folder is closed.
    let numbers: [Int]
    let isViewed: Bool
    let toggle: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 0) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.palette(\.secondaryText))
                    .rotationEffect(.degrees(isOpen ? 90 : 0))
                    .frame(width: FileRowLayout.chevron, alignment: .leading)
                FolderIcon(name: folder.name).opacity(isViewed ? 0.5 : 1)
                FileRowText(
                    name: folder.name, truncation: .head, numbers: numbers,
                    additions: isOpen ? 0 : folder.additions, deletions: isOpen ? 0 : folder.deletions
                )
                .padding(.leading, 6)
                if !isOpen {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .semibold))
                        .opacity(isViewed ? 1 : 0)
                        .frame(width: FileRowLayout.slot)
                        .padding(.leading, 6)
                        .accessibilityHidden(true)
                }
            }
            .font(.system(size: 12.5))
            .foregroundStyle(.palette(\.secondaryText))
        }
        .buttonStyle(FileRowStyle(depth: folder.depth, isHovered: isHovered))
        .onHover { isHovered = $0 }
        .help(folder.path)
        .contextMenu { FolderMenu(folder: folder, isViewed: isViewed) }
        .accessibilityValue((isOpen ? "Open" : "Closed") + (isViewed ? ", viewed" : ""))
    }
}

import DesignSystem
import SwiftUI

/// The picture for a kind of file. It says nothing the name doesn't, so VoiceOver skips it.
struct FileIcon: View {
    let path: String

    var body: some View { Icon(name: FileIconName.file(at: path)) }
}

/// The picture for a folder. It is the same open and closed: the chevron tells which.
struct FolderIcon: View {
    let name: String

    var body: some View { Icon(name: FileIconName.folder(named: name)) }
}

private struct Icon: View {
    let name: String

    var body: some View {
        Image(decorative: name)
            .resizable()
            .frame(width: 16, height: 16)
    }
}

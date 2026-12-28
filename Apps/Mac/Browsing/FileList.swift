import DesignSystem
import PullRequests
import Reading
import Reviews
import SwiftUI

/// The files in their folders. Clicking one shows it in the pane being read.
struct FileList: View {
    let review: Review
    let search: String
    let place: FocusState<FileSidebar.Place?>.Binding

    @Environment(Reader.self) private var reader
    @Environment(ReadingSession.self) private var session
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @Environment(\.isEnabled) private var isEnabled

    @State private var closedFolders: Set<String> = []
    /// While searching every folder starts open, without forgetting which ones were not.
    @State private var closedInSearch: Set<String> = []
    @State private var isNarrow = false
    /// The row the keyboard is on.
    @State private var highlighted: FileTree.Row.ID?

    var body: some View {
        let rows = rows
        let highlighted = place.wrappedValue == .list ? highlightedRow(in: rows)?.id : nil

        ScrollViewReader { scroll in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(rows) { row in
                        view(for: row)
                            .modifier(CurrentRow(row: row))
                            .environment(\.isHighlightedRow, row.id == highlighted)
                            // Moves in one piece, and is out of the way at once when its folder closes.
                            .geometryGroup()
                            .transition(.asymmetric(insertion: .opacity, removal: .identity))
                    }
                }
                .padding(.horizontal, WindowLayout.margin)
                .slimScrollBar()
                .disabled(!isEnabled)
            }
            // Out of sight only the rows are disabled. A scroll view would come back from it with
            // another scroll bar.
            .environment(\.isEnabled, true)
            .contentMargins(.vertical, 4, for: .scrollContent)
            .background { CurrentRowFollowing(rows: rows) { scroll.scrollTo($0) } }
            .onChange(of: highlighted) { if let highlighted { scroll.scrollTo(highlighted) } }
        }
        .environment(\.rowStep, isNarrow ? FileRowLayout.narrowStep : FileRowLayout.chevron)
        .onGeometryChange(for: Bool.self) { $0.size.width < FileRowLayout.narrowWidth } action: { isNarrow = $0 }
        .overlay { if rows.isEmpty { nothingHere } }
        // Only a key brings the keyboard here. A click leaves it in the diff.
        .focusable(reader.isInFileList)
        .focusEffectDisabled()
        .focused(place, equals: .list)
        .readsKeys(perform)
        .onKeyPress(phases: .down, action: press)
        .onChange(of: search) { closedInSearch = [] }
        .onChange(of: place.wrappedValue) { self.highlighted = nil }
    }

    @ViewBuilder
    private func view(for row: FileTree.Row) -> some View {
        switch row {
        case .folder(let folder, let isOpen):
            FolderRow(
                folder: folder, isOpen: isOpen,
                numbers: isOpen ? [] : numbers(in: Set(folder.filePaths)),
                isViewed: review.viewed.isSuperset(of: folder.filePaths)
            ) {
                withAnimation(reducesMotion ? nil : FileRowLayout.folding) { setOpen(folder, !isOpen) }
            }
        case .file(let file, let depth):
            FileRow(
                file: file, depth: depth,
                numbers: numbers(in: [file.path]),
                isViewed: review.hasViewed(file)
            )
        }
    }

    private var nothingHere: some View {
        Text(search.isEmpty ? review.pullRequest.explanationWithoutFiles : "No file has that name")
            .font(.system(size: 12.5))
            .foregroundStyle(.palette(\.secondaryText))
            .frame(maxHeight: .infinity, alignment: .top)
            .padding(.top, 20)
    }

    private func numbers(in paths: Set<String>) -> [Int] {
        session.ownComments.filter { $0.subject.path.map(paths.contains) == true }.map { session.markup.number(of: $0, in: review) }
    }
}

/// Tells a row whether the file being read is in it. Each row finds out by itself, because another
/// file comes up all the time while someone scrolls, and going through the list takes a frame.
private struct CurrentRow: ViewModifier {
    let row: FileTree.Row

    @Environment(Reader.self) private var reader

    func body(content: Content) -> some View {
        content.environment(\.isCurrentRow, reader.focusedPane.path.flatMap([row].row) != nil)
    }
}

/// Keeps the row of the file being read in view.
private struct CurrentRowFollowing: View {
    let rows: [FileTree.Row]
    let show: (FileTree.Row.ID) -> Void

    @Environment(Reader.self) private var reader

    var body: some View {
        Color.clear.onChange(of: reader.focusedPane.path.flatMap(rows.row)?.id, initial: true) { _, current in
            if let current { show(current) }
        }
    }
}

// MARK: - Rows

extension FileList {
    private var tree: FileTree { FileTree(reader.files.found(by: search)) }

    private var rows: [FileTree.Row] { tree.rows(closed: closed) }

    private var closed: Set<String> {
        get { search.isEmpty ? closedFolders : closedInSearch }
        nonmutating set { if search.isEmpty { closedFolders = newValue } else { closedInSearch = newValue } }
    }

    private func setOpen(_ folder: FileTree.Folder, _ isOpen: Bool) {
        if isOpen { closed.remove(folder.path) } else { closed.insert(folder.path) }
    }

    /// Starts on the file being read, or on the first row.
    private func highlightedRow(in rows: [FileTree.Row]) -> FileTree.Row? {
        rows.first { $0.id == highlighted } ?? reader.focusedPane.path.flatMap(rows.row) ?? rows.first
    }
}

// MARK: - Keyboard

/// Nothing here is animated: a key is pressed many times, and each has to be done at once.
extension FileList {
    /// The same keys as in the diff, as far as they mean something in a list.
    private func perform(_ command: ReadingCommand) {
        switch command {
        case .move(.lines(let step)), .move(.files(let step)), .markLines(let step): move(step)
        case .movePages(let count): move(count * 12)
        case .move(.toTop): move(-rows.count)
        case .move(.toBottom): move(rows.count)
        case .move(.toSide(.old)): closeOrGoUp()
        case .move(.toSide(.new)): openOrGoDown()
        case .toggleFold: toggleFold()
        case .foldAll: closed = tree.folders
        case .unfoldAll: closed = []
        case .toggleViewed: toggleViewed()
        case .copyPath: highlightedFile?.path.copy()
        case .search: place.wrappedValue = .search
        case .split(let edge): open(towards: edge)
        case .focus(.right), .focusNextPane, .cancel: reader.isInFileList = false
        case .showKeys, .toggleSplitDiff, .zoomPane, .makePanesEqual, .closePane, .closeOtherPanes,
             .turnTab, .goToTab, .closeTab: session.perform(command)
        default: break
        }
    }

    /// The keys that only a list has.
    private func press(_ press: KeyPress) -> KeyPress.Result {
        switch (press.key, press.modifiers.contains(.command)) {
        case (.return, true), ("v", false): open(towards: .right)
        case (.return, false), ("o", false): open()
        default: return .ignored
        }
        return .handled
    }

    private var highlightedFile: ChangedFile? {
        if case .file(let file, _) = highlightedRow(in: rows) { file } else { nil }
    }

    private func move(_ step: Int) {
        let rows = rows
        guard let row = highlightedRow(in: rows), let index = rows.firstIndex(of: row) else { return }
        highlighted = rows[min(max(index + step, 0), rows.count - 1)].id
    }

    private func closeOrGoUp() {
        let rows = rows
        guard let row = highlightedRow(in: rows), let index = rows.firstIndex(of: row) else { return }

        if case .folder(let folder, isOpen: true) = row {
            highlighted = row.id
            setOpen(folder, false)
        } else if let parent = rows[..<index].last(where: { $0.depth < row.depth }) {
            highlighted = parent.id
        }
    }

    private func openOrGoDown() {
        guard case .folder(let folder, let isOpen) = highlightedRow(in: rows) else { return }
        if isOpen { move(1) } else { setOpen(folder, true) }
    }

    private func toggleFold() {
        guard case .folder(let folder, let isOpen) = highlightedRow(in: rows) else { return closeOrGoUp() }
        setOpen(folder, !isOpen)
    }

    /// Goes to a file, in the pane being read or in a new one beside it. Folders open and close.
    private func open(towards edge: PaneLayout.Edge? = nil) {
        guard let file = highlightedFile else { return toggleFold() }
        if let edge { reader.split(towards: edge, showing: file.path) } else { reader.show(file.path) }
        reader.isInFileList = false
    }

    private func toggleViewed() {
        guard let file = highlightedFile else { return }
        highlighted = file.path
        session.toggleViewed(file)
    }
}

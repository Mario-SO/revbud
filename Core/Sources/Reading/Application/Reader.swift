import Observation
import PullRequests

/// Someone reading a pull request: the panes they have open, where they are in each, what they
/// folded and what they are searching for. None of it is saved.
@MainActor
@Observable
public final class Reader {
    /// With its files the way they are shown, which may be with more lines than their diffs have.
    public private(set) var pullRequest: PullRequest
    /// The files to read, without the hidden ones.
    public private(set) var files: [ChangedFile]
    /// As GitHub sent it.
    private var original: PullRequest
    private var extent = Extent()

    /// Whether every file opens in a tab of its own, instead of all of them in one scroll.
    public internal(set) var usesTabs = false
    public internal(set) var layout = PaneLayout()
    public private(set) var focusedPane: ReadingPane
    /// The focused pane takes the whole window while this is on.
    public internal(set) var isZoomed = false
    /// Whether the keyboard is in the file list instead of a pane.
    public var isInFileList = false

    public private(set) var folded: Set<String>
    public var isSplitDiff = false
    /// While on, moving the cursor marks lines.
    public var isMarking = false
    public private(set) var matches: SearchMatches?

    /// What is being dragged to a pane, and where it would land.
    public internal(set) var carried: Carried?
    public internal(set) var landing: PaneLayout.Landing?

    private var panes: [PaneLayout.PaneID: ReadingPane]
    /// The ways through the diff that were asked for last.
    @ObservationIgnored private var knownCourses: [KnownCourse] = []
    @ObservationIgnored private var shownFiles = ShownFiles()

    public init(_ pullRequest: PullRequest, files: [ChangedFile], folded: Set<String> = []) {
        let pane = ReadingPane(id: 0, content: .everything)
        pane.path = files.first?.path

        self.pullRequest = pullRequest
        original = pullRequest
        self.files = files
        self.folded = folded
        focusedPane = pane
        panes = [0: pane]
    }

    public var openPanes: [ReadingPane] { layout.panes.compactMap { panes[$0] } }

    /// The file the focused pane is on.
    public var currentFile: ChangedFile? { focusedPane.path.flatMap(pullRequest.file(at:)) }
}

// MARK: - What there is to read

extension Reader {
    /// Takes a new revision, or a new choice of files. Panes stay on their file while it exists.
    ///
    /// - Parameter quoted: The lines that comments are about, by path. They always show.
    public func read(_ pullRequest: PullRequest, files: [ChangedFile], quoted: [String: [DiffLine]] = [:]) {
        if pullRequest.head != original.head {
            extent.forgetTexts()
            shownFiles = ShownFiles()
        }
        original = pullRequest
        _ = quote(quoted)
        show(files.map(\.path))
    }

    /// Takes the lines that comments are about, after one was written or removed.
    public func keep(_ quoted: [String: [DiffLine]]) {
        if quote(quoted) { show(files.map(\.path)) }
    }

    /// Changes nothing when the lines are the same, so that no view hears of it.
    private func quote(_ lines: [String: [DiffLine]]) -> Bool {
        var extent = extent
        guard extent.quote(lines) else { return false }
        self.extent = extent
        return true
    }

    /// Works out what every file looks like now, and keeps every pane in its place.
    private func show(_ paths: [String]) {
        let (before, filesBefore) = (files.map(\.path), files)
        let shown = original.files.map { shownFiles(extent.parts(of: $0)) }
        let byPath = Dictionary(shown.map { ($0.path, $0) }, uniquingKeysWith: { first, _ in first })
        pullRequest = original.showing(shown)
        files = paths.compactMap { byPath[$0] }
        knownCourses = []

        if usesTabs { closeTabs { byPath[$0] == nil } }
        for pane in openPanes {
            if case .file(let path) = pane.content, byPath[path] == nil { pane.content = .everything }
            if let cursor = pane.cursor, !course(in: pane).contains(cursor) {
                pane.cursor = nil
                if let near = nearest(to: cursor, in: pane) { pane.go(to: near, placement: .anywhere) }
            }
            if let path = pane.path, !self.files(in: pane).contains(where: { $0.path == path }) {
                pane.path = self.files(in: pane).first(after: path, in: before)?.path
            }
        }
        if let matches, files != filesBefore { self.matches = SearchMatches(of: matches.text, in: files) }
    }

    public func files(in pane: ReadingPane) -> [ChangedFile] {
        switch pane.content {
        case .everything: files
        case .file(let path): pullRequest.file(at: path).map { [$0] } ?? []
        case .nothing: []
        }
    }

    /// The files that going to the next comment or match passes through. In tabs those are all
    /// of them, because the next one opens when it is reached.
    public var filesInReach: [ChangedFile] {
        guard usesTabs else { return files(in: focusedPane) }
        let shown = Set(files.map(\.path))
        return pullRequest.files.filter { shown.contains($0.path) || $0.path == focusedPane.path }
    }

    /// A file alone in a pane is never folded: there would be nothing left.
    public func isFolded(_ path: String, in pane: ReadingPane) -> Bool {
        pane.content == .everything && folded.contains(path)
    }

    /// The closest line that still shows, for a cursor whose own line went out of the diff.
    func nearest(to cursor: DiffCursor, in pane: ReadingPane) -> DiffCursor? {
        guard let position = cursor.position, let file = files(in: pane).first(where: { $0.path == cursor.path }) else { return nil }
        let distance: (DiffLine) -> Int? = switch position {
        case .old(let number): { $0.oldNumber.map { abs($0 - number) } }
        case .new(let number): { $0.newNumber.map { abs($0 - number) } }
        }
        let course = course(in: pane)
        return file.hunks.flatMap(\.lines)
            .compactMap { line in distance(line).map { (cursor: DiffCursor(path: file.path, position: line.id), distance: $0) } }
            .sorted { $0.distance < $1.distance }
            .first { course.contains($0.cursor) }?.cursor
    }

    func course(in pane: ReadingPane) -> DiffCourse {
        course(through: files(in: pane), folded: pane.content == .everything ? folded : [])
    }

    /// Every key that moves the cursor needs a course, and making one looks at every line. So the
    /// last two are kept: one to move along, and one through folded files too, for comments and
    /// matches. The files only change in `show`, which forgets them. Until then they share their
    /// lines with those here, and comparing them takes no time.
    private func course(through files: [ChangedFile], folded: Set<String>) -> DiffCourse {
        let isSplit = isSplitDiff
        if let known = knownCourses.first(where: { $0.isSplit == isSplit && $0.folded == folded && $0.files == files }) {
            return known.course
        }
        let course = DiffCourse(through: files, folded: folded, isSplit: isSplit)
        knownCourses = [KnownCourse(files: files, folded: folded, isSplit: isSplit, course: course)] + knownCourses.prefix(1)
        return course
    }
}

/// A way through the diff, and what it was made of.
private struct KnownCourse {
    let files: [ChangedFile]
    let folded: Set<String>
    let isSplit: Bool
    let course: DiffCourse
}

// MARK: - More than the changes

extension Reader {
    public var ignoresWhitespace: Bool {
        get { extent.ignoresWhitespace }
        set { change { $0.ignoresWhitespace = newValue } }
    }

    /// Whether files show whole until someone says otherwise about one.
    public var showsWholeFiles: Bool {
        get { extent.showsWholeFiles }
        set { change { $0.showsWholeFiles = newValue } }
    }

    public func isWhole(_ path: String) -> Bool { extent.isWhole(path) }

    /// Shows a whole file, or its changes alone again. Its text has to be here for the first.
    public func showWhole(_ path: String, _ isWhole: Bool) { change { $0.setWhole(path, isWhole) } }

    /// Whether the text of a file has never been looked for.
    public func needsText(of path: String) -> Bool { extent.needsText(of: path) }

    /// Whether there is nothing more to show than the changes: the file is binary, too large, or
    /// not what its diff says.
    public func isBeyondReach(_ path: String) -> Bool { extent.isBeyondReach(path) }

    /// Takes the text of a file, or `nil` when there is none.
    public func take(_ text: String?, of path: String) {
        guard let file = original.file(at: path) else { return }
        change { $0.take(text, of: file) }
    }

    /// Shows more of a gap: its start, its end, or all of it.
    public func open(_ gap: Gap, in path: String, from edge: GapEdge? = nil) {
        guard let end = gap.count.map({ gap.start + $0 }) ?? pullRequest.file(at: path)?.lineCount.map({ $0 + 1 }) else { return }
        let lines = switch edge {
        case .start: gap.start..<min(gap.start + Extent.step, end)
        case .end: max(gap.start, end - Extent.step)..<end
        case nil: gap.start..<end
        }
        change { $0.ask(for: lines, of: path) }
    }

    /// Shows one line that the diff leaves out, with a few around it.
    public func open(line number: Int, in path: String) {
        change { $0.ask(for: (number - 3)...(number + 3), of: path) }
    }

    /// Shows more lines above and below the change the cursor is in.
    public func openAroundCursor() {
        guard
            let cursor = focusedPane.cursor, let file = pullRequest.file(at: cursor.path),
            let index = file.hunks.firstIndex(where: { $0.lines.contains { $0.id == cursor.position } })
        else { return }
        let gaps = file.gaps
        if let above = gaps[index] { open(above, in: file.path, from: .end) }
        if let below = gaps[index + 1] { open(below, in: file.path, from: .start) }
    }

    private func change(_ edit: (inout Extent) -> Void) {
        edit(&extent)
        show(files.map(\.path))
    }
}

/// The end of a gap where lines are added.
public enum GapEdge: Hashable, Sendable {
    /// Goes on from the lines above it.
    case start
    /// Leads up to the lines below it.
    case end
}

// MARK: - Moving

extension Reader {
    public func move(_ motion: Motion) {
        // Alone in its pane, a file has no neighbour. The pane moves on to the next one instead.
        if case .files(let count) = motion, case .file(let path) = focusedPane.content {
            return showFile(count, after: path)
        }
        if case .files = motion, focusedPane.content == .nothing { return files.first.map { show($0.path) } ?? () }
        let cursor = focusedPane.cursorOnScreen(focusedPane.cursor)
        if case .lines = motion, let cursor, cursor != focusedPane.cursor {
            return place(cursor, in: focusedPane)
        }
        guard let destination = course(in: focusedPane).destination(of: motion, from: cursor) else { return }

        let placement: ReadingPane.Jump.Placement = switch motion {
        case .files: .top
        case .changes, .toLine: .middle
        case .lines, .toTop, .toBottom, .toSide: .anywhere
        }
        focusedPane.go(to: destination, placement: placement)
    }

    /// Moves by half a screen. Only the view knows how much that is, because lines wrap.
    public func movePages(_ count: Int) { focusedPane.scrollHalfScreens(count) }

    /// Puts the cursor on a line that is already in view.
    public func place(_ cursor: DiffCursor, in pane: ReadingPane) {
        pane.cursor = cursor
        pane.path = cursor.path
    }

    /// Whether the cursor is on a line of its own side. Where a split diff is blank on that side,
    /// the cursor is on the line across from it.
    public var isOnItsSide: Bool {
        guard isSplitDiff, let cursor = focusedPane.cursor, let file = pullRequest.file(at: cursor.path) else { return true }
        let line = file.hunks.lazy.flatMap(\.lines).first { $0.id == cursor.position }

        return switch (cursor.side, line?.kind) {
        case (.old, .added), (.new, .removed): false
        default: true
        }
    }

    public func centre() {
        if let cursor = focusedPane.cursor { focusedPane.go(to: cursor, placement: .middle) }
    }

    /// Shows a line in the focused pane, whatever the pane was showing.
    public func show(_ cursor: DiffCursor, at placement: ReadingPane.Jump.Placement = .middle) {
        if usesTabs {
            openTab(cursor.path, in: focusedPane)
            return focusedPane.go(to: cursor, placement: placement)
        }
        if !files(in: focusedPane).contains(where: { $0.path == cursor.path }) { focusedPane.content = .file(cursor.path) }
        folded.remove(cursor.path)
        focusedPane.go(to: cursor, placement: placement)
    }

    /// Shows a file in the focused pane: scrolls to it, takes the place of the one there, or
    /// goes to its tab.
    public func show(_ path: String) {
        if usesTabs { return openTab(path, in: focusedPane) }
        guard let start = start(of: path) else { return }
        if !files(in: focusedPane).contains(where: { $0.path == path }) || focusedPane.content != .everything {
            focusedPane.content = .file(path)
        }
        focusedPane.go(to: start, placement: .top)
    }

    /// Goes to the closest of some lines, round and round.
    public func moveToNext(of places: [DiffCursor], backwards: Bool) {
        let here = focusedPane.cursor ?? (usesTabs ? focusedPane.path.flatMap(start(of:)) : nil)
        let next = course(through: filesInReach, folded: [])
            .next(among: places, from: here, backwards: backwards)
        if let next { show(next) }
    }

    /// The first line of a file, or its header when that is all there is.
    public func start(of path: String) -> DiffCursor? {
        guard let file = pullRequest.file(at: path) else { return nil }
        return DiffCourse(through: [file], folded: usesTabs ? [] : folded, isSplit: isSplitDiff).start
    }

    private func showFile(_ count: Int, after path: String) {
        // The file itself may be hidden by now, so its place is looked up among all files.
        guard count != 0, let here = pullRequest.files.firstIndex(where: { $0.path == path }) else { return }
        let shown = Set(files.map(\.path))
        let others = count > 0
            ? Array(pullRequest.files[(here + 1)...])
            : Array(pullRequest.files[..<here].reversed())

        if let file = others.lazy.filter({ shown.contains($0.path) }).dropFirst(abs(count) - 1).first { show(file.path) }
    }
}

// MARK: - Folding

extension Reader {
    public func fold(_ paths: Set<String>, _ isFolded: Bool) {
        if isFolded { folded.formUnion(paths) } else { folded.subtract(paths) }

        // The cursor can't be on a line that is gone.
        for pane in openPanes where pane.content == .everything {
            guard let path = pane.cursor?.path, paths.contains(path), let start = start(of: path) else { continue }
            pane.go(to: start, placement: .anywhere)
        }
    }

    /// Without moving anyone, unlike `fold`.
    func unfold(_ path: String) { folded.remove(path) }

    public func foldAll(_ isFolded: Bool) {
        guard !usesTabs else { return }
        folded = isFolded ? Set(files.map(\.path)) : []
        for pane in openPanes where pane.content == .everything && (isFolded || pane === focusedPane) {
            if let path = pane.path, let start = start(of: path) { pane.go(to: start, placement: .top) }
        }
    }
}

// MARK: - Panes

extension Reader {
    public func pane(_ id: PaneLayout.PaneID) -> ReadingPane? { panes[id] }

    public func focus(_ pane: ReadingPane) {
        isInFileList = false
        guard focusedPane !== pane else { return }
        focusedPane = pane
        isMarking = false
        isZoomed = false
    }

    /// Goes to the pane on one side. Left of the first pane is the file list.
    public func focus(_ edge: PaneLayout.Edge) {
        if let neighbour = layout.neighbour(of: focusedPane.id, towards: edge), let pane = panes[neighbour] {
            focus(pane)
        } else if edge == .left {
            isInFileList = true
        }
    }

    public func focusNextPane() {
        let open = openPanes
        guard let index = open.firstIndex(where: { $0 === focusedPane }) else { return }
        focus(open[(index + 1) % open.count])
    }

    /// Opens a pane beside another. Without a file, it carries on where that one is.
    public func split(_ pane: ReadingPane? = nil, towards edge: PaneLayout.Edge, showing path: String? = nil) {
        let source = pane ?? focusedPane
        guard path != nil || source.content != .nothing else { return }
        split(source, towards: edge, showing: path, from: source)
    }

    /// - Parameter source: The pane whose place in the file the new one takes over.
    func split(_ pane: ReadingPane, towards edge: PaneLayout.Edge, showing path: String?, from source: ReadingPane) {
        fill(layout.split(pane.id, towards: edge), showing: path, from: source)
    }

    /// Opens a file in a pane along a whole side of the window.
    func split(along edge: PaneLayout.Edge, showing path: String, from source: ReadingPane? = nil) {
        fill(layout.split(along: edge), showing: path, from: source ?? focusedPane)
    }

    /// Gives a new pane something to read.
    private func fill(_ id: PaneLayout.PaneID, showing path: String?, from source: ReadingPane) {
        let new: ReadingPane

        if usesTabs, let path = path ?? source.tabs.selected {
            new = ReadingPane(id: id, content: .nothing)
            new.places[path] = source.place(in: path)
            turn(new, to: FileTabs(path))
        } else if let path {
            new = ReadingPane(id: id, content: .file(path))
            if let start = start(of: path) { new.go(to: start, placement: .top) }
        } else {
            new = ReadingPane(id: id, content: source.content)
            new.path = source.path
            if let place = source.cursor ?? source.path.flatMap(start(of:)) { new.go(to: place, placement: .middle) }
        }

        panes[id] = new
        focus(new)
    }

    /// Shows a file in a pane that may not be the focused one, as dropping it there does.
    public func show(_ path: String, in pane: ReadingPane) {
        focus(pane)
        show(path)
    }

    /// Gives the focused pane a whole side of the window.
    public func movePane(_ edge: PaneLayout.Edge) {
        isZoomed = false
        layout.move(focusedPane.id, along: edge)
    }

    /// Returns `false` when it is the last pane, which stays.
    @discardableResult
    public func close(_ pane: ReadingPane) -> Bool {
        let open = openPanes
        guard open.count > 1, let index = open.firstIndex(where: { $0 === pane }) else { return false }

        layout.close(pane.id)
        panes[pane.id] = nil
        if focusedPane === pane { focus(open[index == 0 ? 1 : index - 1]) }
        return true
    }

    public func closeOtherPanes() {
        for pane in openPanes where pane !== focusedPane { close(pane) }
        isZoomed = false
    }

    public func toggleZoom() {
        isZoomed = !isZoomed && openPanes.count > 1
    }

    public func makePanesEqual() { layout.makeEqual() }

    public func place(_ divider: PaneLayout.Divider, at share: Double, snapping: Double) {
        layout.place(divider, at: share, snapping: snapping)
    }

    /// Switches a pane between the file being read and every file, without losing the place.
    public func toggleWholeDiff(in pane: ReadingPane? = nil) {
        let pane = pane ?? focusedPane
        guard !usesTabs, let path = pane.path else { return }

        switch pane.content {
        case .everything:
            pane.content = .file(path)
        case .file:
            guard files.contains(where: { $0.path == path }) else { return }
            pane.content = .everything
        case .nothing: return
        }
        let cursor = pane.cursor.flatMap { $0.path == path && course(in: pane).contains($0) ? $0 : nil }
        if let place = cursor ?? start(of: path) { pane.go(to: place, placement: cursor == nil ? .top : .middle) }
    }
}

// MARK: - Searching

extension Reader {
    /// Leaves the matches as they are when it is cancelled, which the next letter does.
    public func search(for text: String) async {
        let found = text.isEmpty ? nil : await Self.matches(of: text, in: files)
        if !Task.isCancelled { matches = found }
    }

    @concurrent
    private nonisolated static func matches(of text: String, in files: [ChangedFile]) async -> SearchMatches {
        SearchMatches(of: text, in: files)
    }

    public func endSearch() { matches = nil }

    public func moveToMatch(backwards: Bool = false) {
        if let matches { moveToNext(of: matches.places, backwards: backwards) }
    }
}

private extension [ChangedFile] {
    /// Where someone goes on when the file they were on is gone: the next one that is still
    /// here, or the last.
    func first(after path: String, in before: [String]) -> ChangedFile? {
        let next = before.drop { $0 != path }.lazy.compactMap { path in first { $0.path == path } }.first
        return next ?? last
    }
}

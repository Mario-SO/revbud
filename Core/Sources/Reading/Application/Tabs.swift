import PullRequests

/// Reading like in an editor: every file opens in a tab, and every pane has its own.
extension Reader {
    /// Changes between tabs and one scroll through every file. Every pane stays on its file, at
    /// the same lines.
    public func useTabs(_ usesTabs: Bool) {
        guard usesTabs != self.usesTabs else { return }
        let places = openPanes.map { pane in (pane: pane, path: pane.path, place: pane.path.flatMap(pane.place)) }
        self.usesTabs = usesTabs

        for (pane, path, place) in places {
            pane.tabs = FileTabs()
            pane.places = [:]
            pane.content = usesTabs ? .nothing : .everything
            guard let path else {
                if !usesTabs { pane.path = files.first?.path }
                continue
            }
            if usesTabs {
                pane.places[path] = place
                turn(pane, to: FileTabs(path))
            } else {
                // A hidden file isn't in the scroll, and a folded one has no lines to go back to.
                if !files.contains(where: { $0.path == path }) { pane.content = .file(path) }
                unfold(path)
                goBack(to: place, in: path, of: pane)
            }
        }
    }

    /// Goes to the tab of a file, or opens one after the tab that shows. A file that was open
    /// already is where it was left.
    func openTab(_ path: String, in pane: ReadingPane, at index: Int? = nil) {
        guard pullRequest.file(at: path) != nil else { return }
        var tabs = pane.tabs
        tabs.open(path, at: index)
        turn(pane, to: tabs)
    }

    /// Goes to a tab some places further in the focused pane, or back when negative.
    public func turnTab(by count: Int) { change { $0.turn(by: count) } }

    /// Goes to a tab of the focused pane by its number, counting from one.
    public func goToTab(_ number: Int) { change { $0.select(number: number) } }

    /// Closes tabs of a pane. Without any left the pane closes too, unless it is the last one.
    public func closeTabs(_ paths: [String], in pane: ReadingPane) {
        var tabs = pane.tabs
        paths.forEach { tabs.close($0) }
        if tabs.isEmpty, close(pane) { return }
        turn(pane, to: tabs)
    }

    /// Closes the tabs of files that are gone, in every pane.
    func closeTabs(where isGone: (String) -> Bool) {
        for pane in openPanes {
            let gone = pane.tabs.paths.filter(isGone)
            if !gone.isEmpty { closeTabs(gone, in: pane) }
        }
    }

    /// Takes a tab to another pane, with the reader's place in it.
    func moveTab(_ path: String, from source: ReadingPane, to pane: ReadingPane, at index: Int? = nil) {
        if source !== pane {
            pane.places[path] = source.place(in: path)
            closeTabs([path], in: source)
        }
        focus(pane)
        openTab(path, in: pane, at: index)
    }

    /// Shows the selected one of these tabs, where the reader left it.
    func turn(_ pane: ReadingPane, to tabs: FileTabs) {
        if let path = pane.path { pane.places[path] = pane.place(in: path) }
        pane.tabs = tabs
        pane.places = pane.places.filter { tabs.paths.contains($0.key) }
        guard let path = tabs.selected else {
            pane.content = .nothing
            pane.cursor = nil
            return pane.path = nil
        }
        guard pane.content != .file(path) else { return }
        pane.content = .file(path)
        if pane === focusedPane { isMarking = false }
        goBack(to: pane.places[path], in: path, of: pane)
    }

    /// Goes where the reader was in a file, as far as it is still there, or to its start.
    private func goBack(to place: ReadingPane.Place?, in path: String, of pane: ReadingPane) {
        let course = course(in: pane)
        func stillThere(_ cursor: DiffCursor) -> DiffCursor? { course.contains(cursor) ? cursor : nearest(to: cursor, in: pane) }

        pane.path = path
        pane.cursor = place?.cursor.flatMap(stillThere)
        if let top = place?.top, let line = stillThere(top.cursor) {
            pane.scroll(to: line, placement: .back(top.share))
        } else if let cursor = pane.cursor {
            pane.scroll(to: cursor, placement: .middle)
        } else if let start = start(of: path) {
            pane.go(to: start, placement: .top)
        }
    }

    private func change(_ edit: (inout FileTabs) -> Void) {
        guard usesTabs else { return }
        var tabs = focusedPane.tabs
        edit(&tabs)
        turn(focusedPane, to: tabs)
    }
}

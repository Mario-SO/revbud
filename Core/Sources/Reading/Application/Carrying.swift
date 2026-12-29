/// Something on its way to another place in the window.
public enum Carried: Hashable, Sendable {
    case file(String)
    case pane(PaneLayout.PaneID)
    case tab(String, in: PaneLayout.PaneID)

    public var path: String? {
        switch self {
        case .file(let path), .tab(let path, _): path
        case .pane: nil
        }
    }
}

/// Dragging files, tabs and panes. Everything makes room for what is carried before it is let go, so
/// what the reader sees then is what they get.
extension Reader {
    /// The layout as it would be if everything were let go now.
    public var shownLayout: PaneLayout { landed?.layout ?? layout }

    /// The pane that what is carried would be in. It may not exist yet.
    public var landingPane: PaneLayout.PaneID? { landed?.pane }

    /// The tabs of a pane as they would be if everything were let go now.
    public func shownTabs(in pane: ReadingPane) -> FileTabs {
        var tabs = pane.tabs
        if let path = carriedPath, case .among(pane.id, let index) = landing { tabs.open(path, at: index) }
        return tabs
    }

    /// The file being carried, alone or in its tab.
    public var carriedPath: String? { carried?.path }

    public func carry(_ carried: Carried, to landing: PaneLayout.Landing?) {
        isZoomed = false
        self.carried = carried
        self.landing = landing
    }

    /// Lets go of what is carried where it is shown.
    public func land() {
        defer { putBack() }
        guard let carried, let landing else { return }
        if case .among(let id, let index) = landing { return land(carried, in: id, at: index) }
        guard let landed else { return }

        switch (carried, landing) {
        case (.tab(let path, let source), .on(let id)):
            if source != id, let source = pane(source), let pane = pane(id) { moveTab(path, from: source, to: pane) }
        case (.tab(_, let id), _) where hasOneTab(id):
            layout = landed.layout
            if let pane = pane(id) { focus(pane) }
        case (.tab(let path, let source), _):
            guard let source = pane(source) else { return }
            switch landing {
            case .beside(let id, let edge): if let pane = pane(id) { split(pane, towards: edge, showing: path, from: source) }
            case .along(let edge): split(along: edge, showing: path, from: source)
            case .on, .among: break
            }
            closeTabs([path], in: source)
        case (.file(let path), .on(let id)):
            if let pane = pane(id) { show(path, in: pane) }
        case (.file(let path), .beside(let id, let edge)):
            if let pane = pane(id) { split(pane, towards: edge, showing: path) }
        case (.file(let path), .along(let edge)):
            split(along: edge, showing: path)
        case (.pane(let id), _):
            layout = landed.layout
            if let pane = pane(id) { focus(pane) }
        case (_, .among): break
        }
    }

    private func land(_ carried: Carried, in id: PaneLayout.PaneID, at index: Int) {
        guard let pane = pane(id) else { return }
        switch carried {
        case .file(let path):
            focus(pane)
            openTab(path, in: pane, at: index)
        case .tab(let path, let source):
            if let source = self.pane(source) { moveTab(path, from: source, to: pane, at: index) }
        case .pane: break
        }
    }

    /// Whether the pane goes along with its only tab.
    private func hasOneTab(_ id: PaneLayout.PaneID) -> Bool { pane(id)?.tabs.paths.count == 1 }

    /// Lets go of what is carried, and leaves everything as it was.
    public func putBack() {
        carried = nil
        landing = nil
    }

    private var landed: (layout: PaneLayout, pane: PaneLayout.PaneID)? {
        guard var carried, let landing else { return nil }
        var layout = layout
        if case .tab(let path, let source) = carried {
            // On another pane, the tab leaves its own pane behind.
            if case .on = landing { carried = .file(path) } else { carried = hasOneTab(source) ? .pane(source) : .file(path) }
        }

        switch (carried, landing) {
        // The tabs make room for it, and the pane stays as it is.
        case (_, .among): return nil
        case (.tab, _): return nil
        case (.file, .on(let pane)): return (layout, pane)
        case (.file, .beside(let pane, let edge)):
            let new = layout.split(pane, towards: edge)
            return (layout, new)
        case (.file, .along(let edge)):
            let new = layout.split(along: edge)
            return (layout, new)
        // Over its own place, a pane goes nowhere.
        case (.pane(let pane), .on(let own)) where own == pane: break
        case (.pane(let pane), .beside(let own, _)) where own == pane: break
        case (.pane(let pane), .on(let other)): layout.swap(pane, with: other)
        case (.pane(let pane), .beside(let other, let edge)): layout.move(pane, beside: other, towards: edge)
        case (.pane(let pane), .along(let edge)): layout.move(pane, along: edge)
        }
        return if case .pane(let pane) = carried { (layout, pane) } else { nil }
    }
}

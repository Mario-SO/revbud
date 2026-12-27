/// Something on its way to another place in the window.
public enum Carried: Hashable, Sendable {
    case file(String)
    case pane(PaneLayout.PaneID)
}

/// Dragging files and panes. Everything makes room for what is carried before it is let go, so
/// what the reader sees then is what they get.
extension Reader {
    /// The layout as it would be if everything were let go now.
    public var shownLayout: PaneLayout { landed?.layout ?? layout }

    /// The pane that what is carried would be in. It may not exist yet.
    public var landingPane: PaneLayout.PaneID? { landed?.pane }

    public func carry(_ carried: Carried, to landing: PaneLayout.Landing?) {
        isZoomed = false
        self.carried = carried
        self.landing = landing
    }

    /// Lets go of what is carried where it is shown.
    public func land() {
        defer { putBack() }
        guard let carried, let landing, let landed else { return }

        switch (carried, landing) {
        case (.file(let path), .on(let id)):
            if let pane = pane(id) { show(path, in: pane) }
        case (.file(let path), .beside(let id, let edge)):
            if let pane = pane(id) { split(pane, towards: edge, showing: path) }
        case (.file(let path), .along(let edge)):
            split(along: edge, showing: path)
        case (.pane(let id), _):
            layout = landed.layout
            if let pane = pane(id) { focus(pane) }
        }
    }

    /// Lets go of what is carried, and leaves everything as it was.
    public func putBack() {
        carried = nil
        landing = nil
    }

    private var landed: (layout: PaneLayout, pane: PaneLayout.PaneID)? {
        guard let carried, let landing else { return nil }
        var layout = layout

        switch (carried, landing) {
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

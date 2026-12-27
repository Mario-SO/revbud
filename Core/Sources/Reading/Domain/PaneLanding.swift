import CoreGraphics

extension PaneLayout {
    /// Where something being dragged would go.
    public enum Landing: Hashable, Sendable {
        /// Takes room from a pane, on one side of it.
        case beside(PaneID, Edge)
        /// Takes a whole side of the window.
        case along(Edge)
        /// Takes the place of what is there.
        case on(PaneID)
        /// Goes between the tabs of a pane.
        case among(PaneID, at: Int)
    }

    /// What dragging to a point means.
    ///
    /// The rim of the window stands for a whole side of it. The outer part of a pane stands for
    /// that side of the pane, and its middle and its header for the pane itself. A pane too
    /// small to share its room only has a middle.
    ///
    /// - Parameters:
    ///   - header: The height of the header at the top of every pane.
    ///   - tabs: The height of the row of tabs over that header, where there is one.
    ///   - smallest: What a pane still needs to be of use.
    ///   - tab: The place among a pane's tabs that is this far from the pane's left side.
    public func landing(
        at point: CGPoint, in bounds: CGRect, gap: Double, header: Double, tabs: Double = 0, smallest: CGSize,
        tab: (PaneID, Double) -> Int? = { _, _ in nil }
    ) -> Landing? {
        guard bounds.insetBy(dx: -gap, dy: -gap).contains(point) else { return nil }

        let frames = frames(in: bounds, gap: gap, smallest: smallest)
        let row = frames.first { $1.contains(point) && point.y < $1.minY + tabs }
        if let (pane, frame) = row, let index = tab(pane, point.x - frame.minX) { return .among(pane, at: index) }

        let rim = 12.0
        let sides: [(edge: Edge, distance: Double)] = [
            (.left, point.x - bounds.minX), (.right, bounds.maxX - point.x),
            (.up, point.y - bounds.minY), (.down, bounds.maxY - point.y),
        ]
        if panes.count > 1, let side = sides.min(by: { $0.distance < $1.distance }), side.distance < rim {
            return .along(side.edge)
        }

        // Between two panes, the point belongs to the closest.
        guard let (pane, frame) = frames.min(by: { $0.value.distance(to: point) < $1.value.distance(to: point) }) else {
            return nil
        }
        if point.y < frame.minY + tabs + header { return .on(pane) }

        // As shares of the pane, so its corners divide between two sides.
        let shares: [(edge: Edge, share: Double)] = [
            (.left, (point.x - frame.minX) / frame.width), (.right, (frame.maxX - point.x) / frame.width),
            (.up, (point.y - frame.minY) / frame.height), (.down, (frame.maxY - point.y) / frame.height),
        ]
        let closest = shares
            .filter { side in
                side.edge.axis == .horizontal
                    ? frame.width >= smallest.width * 2 + gap
                    : frame.height >= smallest.height * 2 + gap
            }
            .min { $0.share < $1.share }

        return if let closest, closest.share < 0.3 { .beside(pane, closest.edge) } else { .on(pane) }
    }
}

private extension CGRect {
    func distance(to point: CGPoint) -> Double {
        let x = max(minX - point.x, 0, point.x - maxX)
        let y = max(minY - point.y, 0, point.y - maxY)
        return (x * x + y * y).squareRoot()
    }
}

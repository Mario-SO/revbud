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
    }

    /// What dragging to a point means.
    ///
    /// The rim of the window stands for a whole side of it. The outer part of a pane stands for
    /// that side of the pane, and its middle and its header for the pane itself. A pane too
    /// small to share its room only has a middle.
    ///
    /// - Parameters:
    ///   - header: The height of the header at the top of every pane.
    ///   - smallest: What a pane still needs to be of use.
    public func landing(
        at point: CGPoint, in bounds: CGRect, gap: Double, header: Double, smallest: CGSize
    ) -> Landing? {
        guard bounds.insetBy(dx: -gap, dy: -gap).contains(point) else { return nil }

        let rim = 12.0
        let sides: [(edge: Edge, distance: Double)] = [
            (.left, point.x - bounds.minX), (.right, bounds.maxX - point.x),
            (.up, point.y - bounds.minY), (.down, bounds.maxY - point.y),
        ]
        if panes.count > 1, let side = sides.min(by: { $0.distance < $1.distance }), side.distance < rim {
            return .along(side.edge)
        }

        // Between two panes, the point belongs to the closest.
        let frames = frames(in: bounds, gap: gap, smallest: smallest)
        guard let (pane, frame) = frames.min(by: { $0.value.distance(to: point) < $1.value.distance(to: point) }) else {
            return nil
        }
        if point.y < frame.minY + header { return .on(pane) }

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

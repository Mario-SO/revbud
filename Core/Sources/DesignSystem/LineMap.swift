import PullRequests
import SwiftUI

/// Knows where each visible line is, to turn a point under a finger, pencil or pointer into a
/// line. Lines wrap and comments sit between them, so arithmetic on a row height won't do.
@MainActor
public final class LineMap {
    public struct Place: Hashable {
        public let path: String
        public let position: LinePosition
    }

    public nonisolated static let space = "LineMap"

    private var frames: [Place: CGRect] = [:]

    public init() {}

    /// The line at a height, or the closest one when the point is over something else.
    public func place(at y: CGFloat, in path: String? = nil) -> Place? {
        frames
            .filter { path == nil || $0.key.path == path }
            .min { $0.value.distance(to: y) < $1.value.distance(to: y) }?
            .key
    }

    /// The first line that is still in view under a height, which is where someone is reading.
    public func place(under y: CGFloat) -> Place? {
        frames
            .filter { $0.value.maxY > y }
            .min { $0.value.minY < $1.value.minY }?
            .key
    }

    fileprivate func set(_ frame: CGRect?, for place: Place) {
        frames[place] = frame
    }
}

extension View {
    /// Marks the content of a scroll view whose lines are tracked.
    public func tracksLines() -> some View {
        coordinateSpace(.named(LineMap.space))
    }

    public func line(_ position: LinePosition, of path: String, in map: LineMap) -> some View {
        let place = LineMap.Place(path: path, position: position)

        return onGeometryChange(for: CGRect.self) { $0.frame(in: .named(LineMap.space)) } action: { map.set($0, for: place) }
            .onDisappear { map.set(nil, for: place) }
    }
}

private extension CGRect {
    func distance(to y: CGFloat) -> CGFloat {
        max(minY - y, y - maxY, 0)
    }
}

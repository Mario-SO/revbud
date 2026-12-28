import PullRequests
import SwiftUI

/// Knows where each visible line is, to turn a point under a finger, pencil or pointer into a
/// line. Lines wrap and comments sit between them, so arithmetic on a row height won't do.
@MainActor
public final class LineMap {
    public struct Place: Hashable {
        public let path: String
        public let position: LinePosition

        public init(path: String, position: LinePosition) {
            self.path = path
            self.position = position
        }
    }

    public nonisolated static let space = "LineMap"

    /// Kept for lines that scroll away: one that comes back to the same place doesn't say so again.
    private var frames: [Place: CGRect] = [:]
    private var drawn: Set<Place> = []
    /// Rows without a line, such as comments.
    private var others: [DiffPlace: CGRect] = [:]

    public init() {}

    /// The line at a height, or the closest one when the point is over something else.
    ///
    /// - Parameter x: Tells the two sides of a split diff apart.
    public func place(at y: CGFloat, x: CGFloat? = nil, in path: String? = nil) -> Place? {
        closest { place, frame in
            guard path == nil || place.path == path, x.map({ frame.minX <= $0 && $0 <= frame.maxX }) ?? true else { return nil }
            return frame.distance(to: y)
        }
    }

    /// Where a line is, if it is drawn at all.
    public func frame(of place: Place) -> CGRect? { drawn.contains(place) ? frames[place] : nil }

    /// The first line that is still in view under a height, which is where someone is reading.
    public func place(under y: CGFloat) -> Place? {
        closest { $1.maxY > y ? $1.minY : nil }
    }

    /// Every row that is drawn. In a split diff the old line goes by the row it is in, if at all.
    public var rows: [DiffPlace: CGRect] {
        drawn.reduce(into: others) { $0[DiffPlace(path: $1.path, row: .line($1.position))] = frames[$1] }
    }

    /// The line on screen with the smallest distance. Asked for with every frame of scrolling.
    private func closest(_ distance: (Place, CGRect) -> CGFloat?) -> Place? {
        var closest: (place: Place, distance: CGFloat)?
        for place in drawn {
            guard let frame = frames[place], let distance = distance(place, frame) else { continue }
            if closest.map({ distance < $0.distance }) ?? true { closest = (place, distance) }
        }
        return closest?.place
    }

    /// Takes over from what was drawn before, for a diff that knows where its lines are without
    /// asking them.
    public func show(_ lines: [Place: CGRect]) {
        frames = lines
        drawn = Set(lines.keys)
    }

    func set(_ frame: CGRect, for place: Place) { frames[place] = frame }

    func appear(_ place: Place) { drawn.insert(place) }

    func disappear(_ place: Place) { drawn.remove(place) }

    func set(_ frame: CGRect?, for place: DiffPlace) { others[place] = frame }
}

extension View {
    /// Marks the content of a scroll view whose lines are tracked.
    public func tracksLines() -> some View {
        coordinateSpace(.named(LineMap.space))
    }

    public func line(_ position: LinePosition, of path: String, in map: LineMap) -> some View {
        let place = LineMap.Place(path: path, position: position)

        return onGeometryChange(for: CGRect.self) { $0.frame(in: .named(LineMap.space)) } action: { map.set($0, for: place) }
            .onAppear { map.appear(place) }
            .onDisappear { map.disappear(place) }
    }

    /// Says where a row without a line is.
    ///
    /// - Parameter row: Nil for what a file has instead of rows.
    public func row(_ row: DiffRow.ID?, of path: String, in map: LineMap) -> some View {
        modifier(TrackedRow(place: DiffPlace(path: path, row: row), map: map))
    }
}

/// Keeps the frame, because a row that comes back to the same place doesn't say so again.
private struct TrackedRow: ViewModifier {
    let place: DiffPlace
    let map: LineMap

    @State private var frame: CGRect?

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(LineMap.space)) } action: {
                frame = $0
                map.set($0, for: place)
            }
            .onAppear { map.set(frame, for: place) }
            .onDisappear { map.set(nil, for: place) }
    }
}

private extension CGRect {
    func distance(to y: CGFloat) -> CGFloat {
        max(minY - y, y - maxY, 0)
    }
}

import CoreGraphics

/// How the window is divided into panes. A split has two or more parts, and each part is a pane
/// or another split.
public struct PaneLayout: Hashable, Sendable {
    public typealias PaneID = Int

    public enum Axis: Hashable, Sendable {
        /// Side by side.
        case horizontal
        /// One above the other.
        case vertical
    }

    public enum Edge: Hashable, Sendable, CaseIterable {
        case left, right, up, down

        var axis: Axis { self == .left || self == .right ? .horizontal : .vertical }
        var isLeading: Bool { self == .left || self == .up }
    }

    fileprivate indirect enum Node: Hashable, Sendable {
        case pane(PaneID)
        case split(Split)
    }

    fileprivate struct Split: Hashable, Sendable {
        let id: Int
        let axis: Axis
        var parts: [Node]
        /// How much of the split each part takes. They add up to one.
        var shares: [Double]
    }

    /// The line between two parts of a split, which can be dragged.
    public struct Divider: Sendable, Identifiable {
        public struct ID: Hashable, Sendable {
            fileprivate let split: Int
            fileprivate let index: Int
        }

        public let id: ID
        public let axis: Axis
        public let frame: CGRect
        /// How long the split is along its axis, to turn a drag into a share.
        public let length: Double
        /// How much of the split the part before the line takes.
        public var share: Double { shares[id.index] }

        /// What every part of the split takes as it is shown, and what it can't do without.
        fileprivate let shares: [Double]
        fileprivate let smallest: [Double]
    }

    private var root: Node
    private var lastID: Int

    public init() {
        root = .pane(0)
        lastID = 0
    }
}

// MARK: - Changing

extension PaneLayout {
    /// The panes from left to right and top to bottom.
    public var panes: [PaneID] { root.panes }

    /// Makes room for a new pane beside another, and returns it.
    @discardableResult
    public mutating func split(_ pane: PaneID, towards edge: Edge) -> PaneID {
        let new = nextID()
        insert(new, beside: pane, towards: edge)
        return new
    }

    /// Takes a pane out and gives its room to the others. The last pane stays.
    public mutating func close(_ pane: PaneID) {
        root = root.removing(pane) ?? root
    }

    /// Puts a pane beside another one.
    public mutating func move(_ pane: PaneID, beside other: PaneID, towards edge: Edge) {
        guard pane != other, panes.contains(other), let rest = root.removing(pane) else { return }
        root = rest
        insert(pane, beside: other, towards: edge)
    }

    /// Makes room for a new pane along a whole side of the window, and returns it.
    @discardableResult
    public mutating func split(along edge: Edge) -> PaneID {
        let new = nextID()
        insert(new, along: edge)
        return new
    }

    /// Gives a pane a whole side of the window.
    public mutating func move(_ pane: PaneID, along edge: Edge) {
        guard panes.contains(pane), let rest = root.removing(pane) else { return }
        root = rest
        insert(pane, along: edge)
    }

    /// Two panes change places. The room at each place stays as it is.
    public mutating func swap(_ pane: PaneID, with other: PaneID) {
        root = root.renaming { $0 == pane ? other : $0 == other ? pane : $0 }
    }

    /// Puts a divider where the part before it takes this share of the split, as far as both sides
    /// allow. Close to the middle it settles there, so equal panes are easy to get.
    public mutating func place(_ divider: Divider, at share: Double, snapping: Double = 0) {
        root.change(divider.id.split) { split in
            let (before, after) = (divider.id.index, divider.id.index + 1)
            guard split.parts.count == divider.shares.count else { return }

            let both = divider.shares[before] + divider.shares[after]
            let (first, last) = (divider.smallest[before], both - divider.smallest[after])
            guard first <= last else { return }

            let wanted = abs(share - both / 2) < snapping ? both / 2 : share
            split.shares = divider.shares
            split.shares[before] = min(max(wanted, first), last)
            split.shares[after] = both - split.shares[before]
        }
    }

    public mutating func makeEqual() {
        root = root.equal
    }

    private mutating func insert(_ new: PaneID, beside pane: PaneID, towards edge: Edge) {
        let id = nextID()
        root = root.inserting(new, beside: pane, towards: edge, splitID: id)
    }

    private mutating func insert(_ new: PaneID, along edge: Edge) {
        let id = nextID()
        root = root.inserting(new, along: edge, splitID: id)
    }

    private mutating func nextID() -> Int {
        lastID += 1
        return lastID
    }
}

// MARK: - Measuring

extension PaneLayout {
    /// Where every pane goes, with a gap between neighbours. As long as there is room, none is
    /// smaller than `smallest`: the others give it some of theirs.
    public func frames(in bounds: CGRect, gap: Double = 0, smallest: CGSize = .zero) -> [PaneID: CGRect] {
        var frames: [PaneID: CGRect] = [:]
        root.measure(in: bounds, gap: gap, smallest: smallest) { frames[$0] = $1 } divider: { _ in }
        return frames
    }

    /// The gaps between panes.
    public func dividers(in bounds: CGRect, gap: Double = 0, smallest: CGSize = .zero) -> [Divider] {
        var dividers: [Divider] = []
        root.measure(in: bounds, gap: gap, smallest: smallest) { _, _ in } divider: { dividers.append($0) }
        return dividers
    }

    /// The pane next to this one. When there are several, the one that shares most of its side.
    public func neighbour(of pane: PaneID, towards edge: Edge) -> PaneID? {
        let frames = frames(in: CGRect(x: 0, y: 0, width: 1, height: 1))
        guard let frame = frames[pane] else { return nil }

        var best: (pane: PaneID, shared: Double, corner: Double)?
        for (other, otherFrame) in frames where other != pane && otherFrame.touches(edge, of: frame) {
            let shared = otherFrame.sharedLength(with: frame, along: edge.axis)
            let corner = otherFrame.minX + otherFrame.minY
            guard shared > 0.001 else { continue }

            // Between equals, the one closer to the top left.
            if let best, shared < best.shared - 0.001 { continue }
            if let best, shared < best.shared + 0.001, corner >= best.corner { continue }
            best = (other, shared, corner)
        }
        return best?.pane
    }
}

private extension PaneLayout.Split {
    /// Everyone gives up a little, so the new part gets an equal share.
    mutating func insert(_ part: PaneLayout.Node, at index: Int) {
        let share = 1 / Double(parts.count + 1)
        shares = shares.map { $0 * (1 - share) }
        parts.insert(part, at: index)
        shares.insert(share, at: index)
    }

    /// The shares, once parts that would be too small have taken what they need from the rest.
    func shares(smallest: [Double]) -> [Double] {
        let needed = smallest.reduce(0, +)
        guard needed < 1 else { return smallest.map { $0 / needed } }

        var small: Set<Int> = []
        while true {
            let left = 1 - small.map { smallest[$0] }.reduce(0, +)
            let wanted = shares.indices.filter { !small.contains($0) }.map { shares[$0] }.reduce(0, +)
            let fitting = shares.indices.map { small.contains($0) ? smallest[$0] : shares[$0] / wanted * left }
            let tooSmall = fitting.indices.filter { !small.contains($0) && fitting[$0] < smallest[$0] }
            if tooSmall.isEmpty { return fitting }
            small.formUnion(tooSmall)
        }
    }
}

private extension PaneLayout.Node {
    var panes: [PaneLayout.PaneID] {
        switch self {
        case .pane(let pane): [pane]
        case .split(let split): split.parts.flatMap(\.panes)
        }
    }

    /// `nil` when nothing is left.
    func removing(_ pane: PaneLayout.PaneID) -> Self? {
        switch self {
        case .pane(let own):
            return own == pane ? nil : self
        case .split(var split):
            let kept = zip(split.parts, split.shares).compactMap { part, share in
                part.removing(pane).map { (part: $0, share: share) }
            }
            guard kept.count > 1 else { return kept.first?.part }

            let total = kept.map(\.share).reduce(0, +)
            split.parts = kept.map(\.part)
            split.shares = kept.map { $0.share / total }
            return .split(split)
        }
    }

    /// Splitting along a split's own axis adds a part to it, so three panes in a row are equals
    /// and not a half and two quarters.
    func inserting(
        _ new: PaneLayout.PaneID, beside pane: PaneLayout.PaneID, towards edge: PaneLayout.Edge, splitID: Int
    ) -> Self {
        switch self {
        case .pane(let own):
            return own == pane ? inserting(new, along: edge, splitID: splitID) : self
        case .split(var split):
            if split.axis == edge.axis, let index = split.parts.firstIndex(of: .pane(pane)) {
                split.insert(.pane(new), at: edge.isLeading ? index : index + 1)
            } else {
                split.parts = split.parts.map { $0.inserting(new, beside: pane, towards: edge, splitID: splitID) }
            }
            return .split(split)
        }
    }

    /// Puts a pane beside all of this.
    func inserting(_ new: PaneLayout.PaneID, along edge: PaneLayout.Edge, splitID: Int) -> Self {
        if case .split(var split) = self, split.axis == edge.axis {
            split.insert(.pane(new), at: edge.isLeading ? 0 : split.parts.count)
            return .split(split)
        }
        let parts: [Self] = edge.isLeading ? [.pane(new), self] : [self, .pane(new)]
        return .split(PaneLayout.Split(id: splitID, axis: edge.axis, parts: parts, shares: [0.5, 0.5]))
    }

    func renaming(_ name: (PaneLayout.PaneID) -> PaneLayout.PaneID) -> Self {
        switch self {
        case .pane(let own):
            return .pane(name(own))
        case .split(var split):
            split.parts = split.parts.map { $0.renaming(name) }
            return .split(split)
        }
    }

    var equal: Self {
        guard case .split(var split) = self else { return self }
        split.parts = split.parts.map(\.equal)
        split.shares = split.parts.map { _ in 1 / Double(split.parts.count) }
        return .split(split)
    }

    mutating func change(_ id: Int, _ edit: (inout PaneLayout.Split) -> Void) {
        guard case .split(var split) = self else { return }
        if split.id == id {
            edit(&split)
        } else {
            for index in split.parts.indices { split.parts[index].change(id, edit) }
        }
        self = .split(split)
    }

    /// The least room all of this needs.
    func smallest(_ pane: CGSize, gap: Double) -> CGSize {
        guard case .split(let split) = self else { return pane }
        let parts = split.parts.map { $0.smallest(pane, gap: gap) }
        let (widths, heights) = (parts.map(\.width), parts.map(\.height))
        let gaps = CGFloat(gap) * CGFloat(parts.count - 1)
        return split.axis == .horizontal
            ? CGSize(width: widths.reduce(gaps, +), height: heights.max() ?? 0)
            : CGSize(width: widths.max() ?? 0, height: heights.reduce(gaps, +))
    }

    func measure(
        in bounds: CGRect, gap: Double, smallest: CGSize,
        pane: (PaneLayout.PaneID, CGRect) -> Void,
        divider: (PaneLayout.Divider) -> Void
    ) {
        switch self {
        case .pane(let own):
            pane(own, bounds)
        case .split(let split):
            let isRow = split.axis == .horizontal
            let whole = isRow ? bounds.width : bounds.height
            let length = max(0, whole - gap * Double(split.parts.count - 1))
            let least = split.parts.map { part -> Double in
                let size = part.smallest(smallest, gap: gap)
                return (isRow ? size.width : size.height) / max(1, length)
            }
            let shares = split.shares(smallest: least)
            var start = isRow ? bounds.minX : bounds.minY

            func slice(_ length: Double) -> CGRect {
                isRow
                    ? CGRect(x: start, y: bounds.minY, width: length, height: bounds.height)
                    : CGRect(x: bounds.minX, y: start, width: bounds.width, height: length)
            }

            for (index, part) in split.parts.enumerated() {
                let own = length * shares[index]
                part.measure(in: slice(own), gap: gap, smallest: smallest, pane: pane, divider: divider)
                start += own

                guard index < split.parts.count - 1 else { break }
                divider(PaneLayout.Divider(
                    id: .init(split: split.id, index: index), axis: split.axis, frame: slice(gap),
                    length: length, shares: shares, smallest: least
                ))
                start += gap
            }
        }
    }
}

private extension CGRect {
    func touches(_ edge: PaneLayout.Edge, of other: CGRect) -> Bool {
        let distance = switch edge {
        case .left: maxX - other.minX
        case .right: minX - other.maxX
        case .up: maxY - other.minY
        case .down: minY - other.maxY
        }
        return abs(distance) < 0.001
    }

    func sharedLength(with other: CGRect, along axis: PaneLayout.Axis) -> Double {
        axis == .horizontal
            ? min(maxY, other.maxY) - max(minY, other.minY)
            : min(maxX, other.maxX) - max(minX, other.minX)
    }
}

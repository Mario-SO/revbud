import DesignSystem
import PullRequests
import Reading
import Reviews
import SwiftUI

/// One pane: a diff, with the pane's own buttons in the corner. Its top bar can be dragged.
struct PaneView: View {
    let review: Review
    let pane: ReadingPane

    @Environment(ReadingSession.self) private var session
    @Environment(Reader.self) private var reader
    @State private var frame = CGRect.zero

    var body: some View {
        let isAlone = reader.openPanes.count == 1
        let buttons = PaneButtons(pane: pane, isAlone: isAlone, paneWidth: frame.width)

        DiffView(review: review, pane: pane)
            .environment(\.headerTrailingInset, buttons.width)
            .environment(\.isPaneNarrow, frame.width < 300)
            .overlay { if pane.content == .nothing { NoFileOpen() } else if reader.files(in: pane).isEmpty { nothingHere } }
            .overlay(alignment: .topTrailing) { buttons.staysAtPaneEdge() }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame = $0 }
            .carries { (0..<WindowLayout.headerHeight).contains($0.y - frame.minY) ? carried : nil }
            .background(alignment: .top) {
                if carried != nil { Color.clear.frame(height: WindowLayout.headerHeight).keepsWindowStill() }
            }
    }

    private var nothingHere: some View {
        Text(review.pullRequest.explanationWithoutFiles)
            .foregroundStyle(.palette(\.secondaryText))
            .allowsHitTesting(false)
    }

    /// The top bar carries the pane. With only one there is nowhere to take it, so then it
    /// carries the file, out of the whole diff and into a pane of its own.
    private var carried: Carried? {
        if reader.openPanes.count > 1 { return .pane(pane.id) }
        if pane.tabs.paths.count > 1 { return pane.tabs.selected.map { .tab($0, in: pane.id) } }
        return pane.content == .everything ? pane.path.map(Carried.file) : nil
    }
}

/// After the last tab was closed.
private struct NoFileOpen: View {
    var body: some View {
        VStack(spacing: 6) {
            Text("No file open").foregroundStyle(.palette(\.text))
            HStack(spacing: 5) {
                Text("Choose one in the sidebar, or press")
                KeyCaps(WindowCommand.goToFile.keys)
            }
            .foregroundStyle(.palette(\.secondaryText))
        }
        .accessibilityElement(children: .combine)
        .allowsHitTesting(false)
    }
}

/// Split, more, close. They keep their place in the top corner while files scroll under them.
/// In a narrow pane they move into the menu, so the file's name still has room.
private struct PaneButtons: View {
    let pane: ReadingPane
    let isAlone: Bool
    let paneWidth: CGFloat

    private var canSplit: Bool { isAlone || paneWidth >= 250 }
    private var canClose: Bool { !isAlone && paneWidth >= 180 }

    /// With the margin, for the headers to stay clear of.
    var width: CGFloat { CGFloat([canSplit, true, canClose].count(where: \.self)) * 28 + 6 }

    @Environment(ReadingSession.self) private var session
    @Environment(Reader.self) private var reader

    var body: some View {
        HStack(spacing: 0) {
            if canSplit {
                QuietButton("Split to the right", systemImage: "rectangle.split.2x1") { reader.split(pane, towards: .right) }
            }
            Menu("Pane", systemImage: "ellipsis") {
                if !canSplit {
                    Button("Split Right", systemImage: "rectangle.split.2x1") { reader.split(pane, towards: .right) }
                }
                Button("Split Down", systemImage: "rectangle.split.1x2") { reader.split(pane, towards: .down) }
                if !reader.usesTabs {
                    Button(
                        pane.content == .everything ? "Show Only This File" : "Show All Files",
                        systemImage: pane.content == .everything ? "doc.text" : "doc.on.doc"
                    ) {
                        reader.focus(pane)
                        reader.toggleWholeDiff(in: pane)
                    }
                }
                if !isAlone {
                    Divider()
                    Button(reader.isZoomed ? "Show All Panes" : "Zoom Pane", systemImage: "arrow.up.left.and.arrow.down.right") {
                        reader.focus(pane)
                        reader.toggleZoom()
                    }
                    Button("Make Panes Equal", systemImage: "equal.square") { reader.makePanesEqual() }
                    Button("Close Other Panes", systemImage: "xmark.square") {
                        reader.focus(pane)
                        reader.closeOtherPanes()
                    }
                    if !canClose {
                        Button("Close Pane", systemImage: "xmark") { session.close(pane) }
                    }
                }
            }
            .menuStyle(.quiet)
            if canClose {
                QuietButton("Close pane", systemImage: "xmark") { session.close(pane) }
            }
        }
        .padding(.trailing, 6)
        .frame(height: WindowLayout.headerHeight)
    }
}

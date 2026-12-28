import Appearance
import DesignSystem
import Reading
import Reviews
import SwiftUI

/// The files open in one pane, in a row above it on the window's surface. The tabs share the
/// room, and the one that shows is lifted off the others.
struct TabStrip: View {
    let review: Review
    let pane: ReadingPane

    @Environment(ReadingSession.self) private var session
    @Environment(Reader.self) private var reader
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var frame = CGRect.zero
    @State private var position = ScrollPosition()
    @State private var hovered: String?

    var body: some View {
        HStack(spacing: 4) {
            row.frame(maxWidth: .infinity)
            QuietButton("Open a file in a new tab (\(WindowCommand.goToFile.keys))", systemImage: "plus") {
                reader.focus(pane)
                session.perform(.goToFile)
            }
        }
        .frame(height: WindowLayout.headerHeight)
    }

    private var row: some View {
        let tabs = reader.shownTabs(in: pane)
        let row = TabRow(count: tabs.paths.count, width: frame.width)
        let names = TabName.names(of: tabs.paths)

        return ScrollView(.horizontal) {
            ZStack(alignment: .leading) {
                ForEach(tabs.paths, id: \.self) { path in
                    let index = tabs.paths.firstIndex(of: path) ?? 0
                    let isCarriedHere = path == reader.carriedPath && isLandingHere

                    FileTab(
                        path: path, name: names[path],
                        isSelected: path == tabs.selected, isAlone: tabs.paths.count == 1,
                        isHovered: path == hovered && reader.carried == nil,
                        hasSeparator: hasSeparator(after: index, in: tabs),
                        choose: { choose(path) }, close: { session.closeTabs([path], in: pane) }
                    )
                    .frame(width: row.tabWidth, height: WindowLayout.tabHeight)
                    .contextMenu { TabMenu(path: path, pane: pane) }
                    .onHover { isHovered in
                        if isHovered { hovered = path } else if hovered == path { hovered = nil }
                    }
                    // On its way to somewhere else, its place here stays until it is let go.
                    .opacity(reader.carried == .tab(path, in: pane.id) && !isLandingHere ? 0.4 : 1)
                    .modifier(TabPlace(
                        x: row.tabWidth * Double(index), width: row.tabWidth, row: frame,
                        scrolled: session.tabOffsets[pane.id] ?? 0, isCarried: isCarriedHere
                    ))
                    .zIndex(isCarriedHere ? 1 : 0)
                    .transition(.opacity)
                }
            }
            .frame(width: row.length, height: WindowLayout.tabHeight, alignment: .leading)
            .animation(motion, value: TabMotion(paths: tabs.paths, isCarried: isLandingHere))
        }
        .scrollIndicators(.never)
        .scrollPosition($position)
        .scrollBounceBehavior(.basedOnSize)
        .onScrollGeometryChange(for: CGFloat.self, of: \.contentOffset.x) { session.tabOffsets[pane.id] = $1 }
        .modifier(FadingEnds())
        .clipShape(.capsule)
        .background { if tabs.paths.count > 1 { Trough() } }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
            frame = $0
            session.tabWidths[pane.id] = $0.width
        }
        .onChange(of: tabs.selected, initial: true) { show(tabs) }
        .onChange(of: tabs.paths) { show(tabs) }
        .onChange(of: frame.width) { show(tabs) }
        .carries(carried)
        .keepsWindowStill()
        .allowsWindowActivationEvents(true)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Tabs")
        .accessibilityAddTraits(.isTabBar)
    }

    private var isLandingHere: Bool {
        if case .among(pane.id, _) = reader.landing { true } else { false }
    }

    /// Only what the pointer does moves. A key has to be done at once.
    private var motion: Animation? {
        reducesMotion || NSApp.currentEvent?.isFromPointer != true ? nil : .smooth(duration: 0.18)
    }

    /// Between two tabs that lie flat. A lifted one has an outline of its own.
    private func hasSeparator(after index: Int, in tabs: FileTabs) -> Bool {
        guard index < tabs.paths.count - 1 else { return false }
        return tabs.paths[index...(index + 1)].allSatisfy { $0 != tabs.selected && $0 != hovered }
    }

    private func choose(_ path: String) {
        reader.focus(pane)
        reader.show(path)
    }

    /// Brings the selected tab into view when there are more than fit.
    private func show(_ tabs: FileTabs) {
        let row = TabRow(count: tabs.paths.count, width: frame.width)
        guard row.length > frame.width, let index = tabs.selected.flatMap(tabs.paths.firstIndex) else { return }
        let start = row.tabWidth * Double(index)
        let offset = session.tabOffsets[pane.id] ?? 0
        let nearest = min(max(offset, start + row.tabWidth - frame.width), start)
        // The row has to be as long as it is going to be first.
        if nearest != offset { Task { position.scrollTo(x: nearest) } }
    }

    private func carried(from start: CGPoint) -> Carried? {
        let paths = pane.tabs.paths
        let row = TabRow(count: paths.count, width: frame.width)
        let x = start.x - frame.minX + (session.tabOffsets[pane.id] ?? 0)
        // The row takes the pointer up to the window's edge, where a drag moves the window.
        guard !paths.isEmpty, frame.contains(start) else { return nil }
        let index = row.index(at: x)
        session.grip = x / row.tabWidth - Double(index)
        return .tab(paths[index], in: pane.id)
    }
}

private struct TabMotion: Equatable {
    let paths: [String]
    let isCarried: Bool
}

private extension NSEvent {
    var isFromPointer: Bool {
        switch type {
        case .leftMouseDown, .leftMouseDragged, .leftMouseUp, .rightMouseUp, .otherMouseUp, .mouseMoved: true
        default: false
        }
    }
}

/// Puts a tab in its place in the row. The one being carried is where the pointer holds it.
private struct TabPlace: ViewModifier {
    let x: Double
    let width: Double
    let row: CGRect
    /// How far the row is scrolled.
    let scrolled: Double
    let isCarried: Bool

    @Environment(ReadingSession.self) private var session

    func body(content: Content) -> some View {
        content
            .offset(x: isCarried ? held : x)
            .transaction { if isCarried { $0.animation = nil } }
    }

    /// It stays inside of what shows of the row.
    private var held: Double {
        let start = session.pointer.x - row.minX - width * session.grip
        return min(max(start, 0), max(0, row.width - width)) + scrolled
    }
}

/// What the tabs lie in. Like the window's own controls, it recedes while another app is in front.
private struct Trough: View {
    @Environment(\.palette) private var palette
    @Environment(\.appearsActive) private var isActive

    var body: some View {
        Capsule().fill(.palette(\.text).opacity(isActive ? (palette.isDark ? 0.08 : 0.05) : 0))
    }
}

/// Lets the tabs fade out at an end where there are more of them.
private struct FadingEnds: ViewModifier {
    @State private var hidden = Hidden()

    private struct Hidden: Equatable {
        var before = false
        var after = false
    }

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Hidden.self) { geometry in
                Hidden(
                    before: geometry.visibleRect.minX > 1,
                    after: geometry.visibleRect.maxX < geometry.contentSize.width - 1
                )
            } action: { hidden = $1 }
            .mask {
                HStack(spacing: 0) {
                    LinearGradient(colors: [.black.opacity(hidden.before ? 0 : 1), .black], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 24)
                    Color.black
                    LinearGradient(colors: [.black, .black.opacity(hidden.after ? 0 : 1)], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 24)
                }
            }
    }
}

/// One tab: the file's icon and name, and a button to close it while the pointer is over it.
private struct FileTab: View {
    let path: String
    let name: TabName?
    let isSelected: Bool
    let isAlone: Bool
    let isHovered: Bool
    let hasSeparator: Bool
    let choose: () -> Void
    let close: () -> Void

    @Environment(\.appearsActive) private var isActive

    var body: some View {
        Button(action: choose) {
            HStack(spacing: 8) {
                FileIcon(path: path)
                title
            }
            .opacity(isActive ? 1 : 0.6)
            .padding(.leading, 12)
            .padding(.trailing, isHovered ? 30 : 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .background { look }
        .overlay(alignment: .trailing) { if isHovered { CloseButton(close: close).padding(.trailing, 7) } }
        .overlay(alignment: .trailing) {
            if hasSeparator { Rectangle().fill(.palette(\.text).opacity(0.1)).frame(width: 1, height: 18) }
        }
        .help(path)
        .accessibilityHidden(true)
        .overlay {
            TabElement(
                label: [name?.file ?? path, name?.folder].compactMap(\.self).joined(separator: ", "),
                isSelected: isSelected, choose: choose, close: close
            )
            .allowsHitTesting(false)
        }
    }

    private var title: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 5) {
                file
                if let folder = name?.folder { faded(folder).frame(minWidth: 0, idealWidth: 48, alignment: .leading) }
            }
            // Without room for both, the folder goes first: the name alone would not tell.
            if let folder = name?.folder {
                HStack(spacing: 0) {
                    faded(folder + "/")
                    file
                }
            } else {
                file
            }
        }
        .font(.system(size: 13))
        .lineLimit(1)
        .fixedSize(horizontal: false, vertical: true)
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        // What doesn't fit fades out, and no letters are lost to an ellipsis.
        .mask(alignment: .trailing) {
            HStack(spacing: 0) {
                Color.black
                LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: 18)
            }
        }
    }

    private var file: some View {
        Text(name?.file ?? path)
            .foregroundStyle(.palette(\.text).opacity(isSelected || isHovered ? 1 : 0.8))
            .fixedSize()
    }

    private func faded(_ folder: String) -> some View {
        Text(folder).foregroundStyle(.palette(\.secondaryText)).fixedSize()
    }

    /// A tab alone has nothing to stand out from.
    @ViewBuilder
    private var look: some View {
        if isAlone {
            Capsule().fill(.palette(\.text).opacity(isHovered ? 0.05 : 0))
        } else if isSelected {
            LiftedTab()
        } else {
            Capsule().fill(.palette(\.text).opacity(isHovered ? 0.06 : 0)).padding(1)
        }
    }
}

private struct LiftedTab: View {
    @Environment(\.palette) private var palette

    var body: some View {
        Capsule()
            .fill(.palette(\.raised))
            // In a dark theme the raised colour alone is as dark as what the tabs lie in.
            .overlay { Capsule().fill(.palette(\.text).opacity(palette.isDark ? 0.1 : 0)) }
            .overlay { Capsule().strokeBorder(.palette(\.text).opacity(palette.isDark ? 0.09 : 0.06), lineWidth: 0.5) }
            .shadow(color: .black.opacity(palette.isDark ? 0.3 : 0.1), radius: 2, y: 0.5)
            .padding(1)
    }
}

private struct CloseButton: View {
    let close: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button("Close tab", systemImage: "xmark", action: close)
            .labelStyle(.iconOnly)
            .buttonStyle(.pressed)
            .font(.system(size: 9, weight: .semibold))
            .foregroundStyle(.palette(isHovered ? \.text : \.secondaryText))
            .frame(width: 18, height: 18)
            .background(.palette(\.text).opacity(isHovered ? 0.1 : 0), in: .circle)
            .contentShape(.circle)
            .onHover { isHovered = $0 }
            .help("Close tab (\(ReadingCommand.closeTab.menuShortcut?.text ?? ""))")
    }
}

private struct TabMenu: View {
    let path: String
    let pane: ReadingPane

    @Environment(ReadingSession.self) private var session
    @Environment(Reader.self) private var reader

    var body: some View {
        Button("Close", systemImage: "xmark") { session.closeTabs([path], in: pane) }
        Button("Close Others", systemImage: "xmark.square") {
            session.closeTabs(pane.tabs.paths.filter { $0 != path }, in: pane)
        }
        .disabled(pane.tabs.paths.count == 1)
        Divider()
        Button("Split Right", systemImage: "rectangle.split.2x1") { reader.split(pane, towards: .right, showing: path) }
        Button("Split Down", systemImage: "rectangle.split.1x2") { reader.split(pane, towards: .down, showing: path) }
        Divider()
        Button("Copy Path", systemImage: "document.on.document") { path.copy() }
    }
}

/// What only AppKit can do for a tab: say that it is one, and hear the middle button. It listens
/// from the side, so that it never stands between the pointer and the tab.
private struct TabElement: NSViewRepresentable {
    let label: String
    let isSelected: Bool
    let choose: () -> Void
    let close: () -> Void

    func makeNSView(context: Context) -> Element { Element() }

    func updateNSView(_ element: Element, context: Context) {
        element.choose = choose
        element.close = close
        element.setAccessibilityLabel(label)
        element.setAccessibilityValue(isSelected)
        element.setAccessibilitySelected(isSelected)
    }

    final class Element: NSView {
        var choose: () -> Void = {}
        var close: () -> Void = {}

        override init(frame: NSRect) {
            super.init(frame: frame)
            setAccessibilityElement(true)
            setAccessibilityRole(.radioButton)
            setAccessibilitySubrole(.tabButtonSubrole)
            setAccessibilityCustomActions([
                NSAccessibilityCustomAction(name: String(localized: "Close tab")) { [weak self] in
                    self?.close()
                    return true
                },
            ])
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("Only made in code") }

        override func accessibilityPerformPress() -> Bool {
            choose()
            return true
        }

        private var clicks: Any?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let clicks { NSEvent.removeMonitor(clicks) }
            clicks = window == nil ? nil : NSEvent.addLocalMonitorForEvents(matching: .otherMouseUp) { [weak self] event in
                guard let self, event.buttonNumber == 2, event.window === window, isUnder(event) else { return event }
                close()
                return nil
            }
        }

        /// A tab that is scrolled out of the row can't be clicked.
        private func isUnder(_ event: NSEvent) -> Bool {
            visibleRect.contains(convert(event.locationInWindow, from: nil))
        }
    }
}

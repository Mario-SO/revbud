import DesignSystem
import SwiftUI

/// Every key at a glance, opened with `?`. It has no search of its own: ⌘K finds a command by
/// name and shows its keys.
struct KeyList: View {
    @Environment(ReadingSession.self) private var session
    @FocusState private var isFocused: Bool
    @State private var scroll = ScrollPosition()
    @State private var offset: CGFloat = 0
    @State private var height: CGFloat = 0

    var body: some View {
        PanelOverDiff(width: 1040, close: close) {
            VStack(spacing: 0) {
                HStack {
                    Text("Keyboard shortcuts")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.palette(\.text))
                    Spacer()
                    QuietButton("Close", systemImage: "xmark", action: close)
                }
                .padding(.leading, 20)
                .padding(.trailing, 10)
                .frame(height: 46)
                Rectangle().fill(.palette(\.text).opacity(0.08)).frame(height: 1)
                keys
            }
        }
        .focusable()
        .focusEffectDisabled()
        .focused($isFocused)
        .onKeyPress(phases: [.down, .repeat], action: read)
        .onAppear { isFocused = true }
    }

    /// As tall as the keys are, and scrolling only in a window too small for them.
    private var keys: some View {
        ViewThatFits(in: .vertical) {
            everyGroup
            ScrollView { everyGroup.slimScrollBar() }
                .scrollPosition($scroll)
                .onScrollGeometryChange(for: CGFloat.self, of: \.contentOffset.y) { offset = $1 }
                .onScrollGeometryChange(for: CGFloat.self, of: \.containerSize.height) { height = $1 }
        }
    }

    private var everyGroup: some View {
        ViewThatFits(in: .horizontal) {
            columns(3)
            columns(2)
            columns(1)
        }
        .padding(20)
    }

    private func columns(_ count: Int) -> some View {
        HStack(alignment: .top, spacing: 28) {
            ForEach(Self.columns(count), id: \.first?.id) { groups in
                VStack(alignment: .leading, spacing: 22) {
                    ForEach(groups) { ShortcutColumn(group: $0) }
                }
                .frame(minWidth: 262, idealWidth: 262, maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// Fills columns in order, starting the next one when a fair share of the rows is behind.
    private static func columns(_ count: Int) -> [[ShortcutGroup]] {
        let total = ShortcutGroup.all.map(\.rowCount).reduce(0, +)
        var before = 0
        var columns = Array(repeating: [ShortcutGroup](), count: count)

        for group in ShortcutGroup.all {
            let middle = before + group.rowCount / 2
            columns[min(middle * count / total, count - 1)].append(group)
            before += group.rowCount
        }
        return columns
    }

    /// Closes with the key that opened it, and scrolls with the keys that scroll the diff.
    private func read(_ press: KeyPress) -> KeyPress.Result {
        let isControl = press.modifiers.contains(.control)

        switch (press.key, press.characters) {
        case (.escape, _), (_, "?"), (_, "q"): close()
        case ("d", _) where isControl: scroll.scrollTo(y: offset + height / 2)
        case ("u", _) where isControl: scroll.scrollTo(y: max(0, offset - height / 2))
        case (_, "G"): scroll.scrollTo(edge: .bottom)
        case (_, "g"): scroll.scrollTo(edge: .top)
        case (.downArrow, _), (_, "j"): scroll.scrollTo(y: offset + 48)
        case (.upArrow, _), (_, "k"): scroll.scrollTo(y: max(0, offset - 48))
        default: return .ignored
        }
        return .handled
    }

    private func close() { session.panel = nil }
}

private extension ShortcutGroup {
    /// Its shortcuts, and room for the title.
    var rowCount: Int { shortcuts.count + 2 }
}

private struct ShortcutColumn: View {
    let group: ShortcutGroup

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(group.title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.palette(\.text))
                .padding(.bottom, 6)
                .accessibilityAddTraits(.isHeader)

            ForEach(group.shortcuts) { shortcut in
                HStack(spacing: 12) {
                    Text(shortcut.title)
                        .font(.system(size: 12.5))
                        .foregroundStyle(.palette(\.secondaryText))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    ShortcutKeys(shortcut: shortcut)
                }
                .frame(minHeight: 26)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

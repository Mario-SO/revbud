import DesignSystem
import SwiftUI

/// How the diff and its files are laid out. The sample does what the switches say, so there is
/// little to explain, and the open review follows at once.
struct ReadingSettings: View {
    private static let standard = CodeStyle()

    @AppStorage(CodeStylePreference.isSplit) private var isSplit = Self.standard.isSplit
    @AppStorage(CodeStylePreference.showsWordChanges) private var showsWordChanges = Self.standard.showsWordChanges
    @AppStorage(ReadingPreference.hidesWhitespaceKey) private var hidesWhitespace = false
    @AppStorage(ReadingPreference.showsWholeFiles) private var showsWholeFiles = false
    @AppStorage(ReadingPreference.showsDiscussions) private var showsDiscussions = true
    @AppStorage(ReadingPreference.usesTabs) private var usesTabs = false

    var body: some View {
        VStack(spacing: 0) {
            CodeSample(.whole(hidesWhitespace: hidesWhitespace, showsWholeFiles: showsWholeFiles, showsDiscussions: showsDiscussions))
                .padding(.horizontal, 20)
                .padding(.vertical, 6)
            form
        }
    }

    private var form: some View {
        Form {
            Section("Changes") {
                Picker(selection: $isSplit) {
                    Text("Unified").tag(false)
                    Text("Side by side").tag(true)
                } label: {
                    SettingLabel("Layout", symbol: "rectangle.split.2x1")
                }
                .pickerStyle(.segmented)
                SettingSwitch(
                    "Changed words", "Marks which part of a line is different.",
                    symbol: "highlighter", isOn: $showsWordChanges
                )
                .slimScrollBar()
                SettingSwitch(
                    "Whitespace changes", "Lines that only moved in or out count as changed.",
                    symbol: "increase.indent", isOn: Binding { !hidesWhitespace } set: { hidesWhitespace = !$0 }
                )
                SettingSwitch(
                    "Whole files", "The unchanged lines too. Each file can still show its changes alone.",
                    symbol: "arrow.up.and.line.horizontal.and.arrow.down", isOn: $showsWholeFiles
                )
                SettingSwitch(
                    "Comments from GitHub", "What others said, under the lines it is about.",
                    symbol: "text.bubble", isOn: $showsDiscussions
                )
            }
            Section("Files") {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 20) {
                        ForEach([false, true], id: \.self) { choice in
                            FilesCard(usesTabs: choice, isChosen: choice == usesTabs) { usesTabs = choice }
                        }
                    }
                    .choosing(usesTabs, from: [false, true], columns: 2) { usesTabs = $0 }
                    .accessibilityLabel("Files")
                    Text(
                        usesTabs
                            ? "Each file opens in a tab. Drag a tab to a side of a pane to split it."
                            : "Every file is in one scroll. Choosing one in the sidebar goes to its place there."
                    )
                    .foregroundStyle(.palette(\.secondaryText))
                }
                .padding(8)
            }
        }
    }
}

private struct FilesCard: View {
    let usesTabs: Bool
    let isChosen: Bool
    let choose: () -> Void

    private let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)

    var body: some View {
        Button(action: choose) {
            VStack(spacing: 10) {
                WindowPicture(usesTabs: usesTabs)
                    .clipShape(shape)
                    .overlay { shape.strokeBorder(.palette(\.text).opacity(0.14)) }
                    .choiceRing(usesTabs, isChosen: isChosen, in: shape)
                Text(title)
                    .fontWeight(isChosen ? .semibold : .regular)
                    .foregroundStyle(.palette(isChosen ? \.text : \.secondaryText))
            }
        }
        .buttonStyle(.pressed)
        .focusable(false)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private var title: LocalizedStringKey { usesTabs ? "Tabs" : "All files" }
}

/// The main window in miniature, with its files under each other or behind tabs.
private struct WindowPicture: View {
    let usesTabs: Bool

    var body: some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 6) {
                ForEach([24.0, 30, 19, 27, 22], id: \.self) { bar(width: $0) }
            }
            .padding(.top, 16)
            .frame(width: 34, alignment: .leading)
            .frame(maxHeight: .infinity, alignment: .top)

            VStack(spacing: 5) {
                if usesTabs { tabs }
                page
            }
        }
        .padding(7)
        .frame(maxWidth: .infinity)
        .frame(height: 124)
        .background(.palette(\.surface))
        .accessibilityHidden(true)
    }

    private var tabs: some View {
        HStack(spacing: 0) {
            ForEach(0..<3) { index in
                bar(width: 20)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background {
                        if index == 0 {
                            Capsule().fill(.palette(\.raised)).strokeBorder(.palette(\.text).opacity(0.16), lineWidth: 0.5)
                        }
                    }
            }
        }
        .frame(height: 12)
        .background(.palette(\.text).opacity(0.08), in: .capsule)
    }

    private var page: some View {
        VStack(alignment: .leading, spacing: 0) {
            if usesTabs {
                file(lines: [48, 62, 40, 70, 54, 36, 58, 44], changed: 2)
            } else {
                file(lines: [48, 62, 40], changed: 1)
                file(lines: [56, 34, 66, 45], changed: 2)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.palette(\.background))
        .clipShape(.rect(cornerRadius: 5, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(.palette(\.text).opacity(0.1), lineWidth: 0.5) }
    }

    private func file(lines: [Double], changed: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule().fill(.palette(\.text).opacity(0.7)).frame(width: 30, height: 3)
                .padding(.horizontal, 7)
                .frame(maxWidth: .infinity, minHeight: 13, alignment: .leading)
                .overlay(alignment: .bottom) { Rectangle().fill(.palette(\.text).opacity(0.1)).frame(height: 0.5) }
            ForEach(lines.indices, id: \.self) { index in
                bar(width: lines[index])
                    .padding(.horizontal, 7)
                    .frame(maxWidth: .infinity, minHeight: 10, alignment: .leading)
                    .background(.palette(\.added).opacity(index == changed ? 0.2 : 0))
            }
        }
    }

    private func bar(width: Double) -> some View {
        Capsule().fill(.palette(\.secondaryText).opacity(0.5)).frame(width: width, height: 3)
    }
}

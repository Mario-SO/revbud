import DesignSystem
import SwiftUI

/// How code is set. The sample stays above the rows, so a change shows wherever they are
/// scrolled to.
struct CodeSettings: View {
    private static let standard = CodeStyle()

    @AppStorage(CodeStylePreference.fontName) private var fontName: String?
    @AppStorage(CodeStylePreference.size) private var size = Self.standard.size
    @AppStorage(CodeStylePreference.tabWidth) private var tabWidth = Self.standard.tabWidth
    @AppStorage(CodeStylePreference.isSplit) private var isSplit = Self.standard.isSplit
    @AppStorage(CodeStylePreference.showsWordChanges) private var showsWordChanges = Self.standard.showsWordChanges

    @AppStorage(ReadingPreference.hidesWhitespaceKey) private var hidesWhitespace = false
    @AppStorage(ReadingPreference.showsWholeFiles) private var showsWholeFiles = false

    var body: some View {
        VStack(spacing: 0) {
            CodeSample()
                .padding(.horizontal, 20)
                .padding(.vertical, 6)
            form
        }
    }

    private var form: some View {
        Form {
            Section("Text") {
                LabeledContent("Font") { FontPicker(fontName: $fontName).fixedSize() }
                LabeledContent("Size") {
                    HStack(spacing: 8) {
                        Text("\(size, format: .number.precision(.fractionLength(0...1))) pt").monospacedDigit()
                        Stepper("Size", value: $size, in: CodeStyle.sizes, step: 0.5).labelsHidden()
                    }
                }
                Picker("Tab width", selection: $tabWidth) {
                    ForEach([2, 4, 8], id: \.self) { Text($0, format: .number).tag($0) }
                }
                .pickerStyle(.segmented)
            }

            Section("Changes") {
                Picker("Layout", selection: $isSplit) {
                    Text("Unified").tag(false)
                    Text("Side by side").tag(true)
                }
                .pickerStyle(.segmented)
                Toggle(isOn: $showsWordChanges) {
                    Text("Highlight changed words")
                    Text("Shows which part of a line is different, not only that it is.")
                        .foregroundStyle(.palette(\.secondaryText))
                }
                Toggle(isOn: $hidesWhitespace) {
                    Text("Hide whitespace changes")
                    Text("Lines that only moved in or out count as unchanged.")
                        .foregroundStyle(.palette(\.secondaryText))
                }
                Toggle(isOn: $showsWholeFiles) {
                    Text("Show whole files")
                    Text("Shows the unchanged lines too. Each file can still show its changes alone.")
                        .foregroundStyle(.palette(\.secondaryText))
                }
            }
        }
    }
}

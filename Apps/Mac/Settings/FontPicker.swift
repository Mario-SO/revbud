import SwiftUI

/// The installed fonts whose letters all have the same width, each written in itself. This is
/// an AppKit menu, where every item can have its own font.
struct FontPicker: NSViewRepresentable {
    @Binding var fontName: String?

    func makeCoordinator() -> Coordinator { Coordinator(fontName: $fontName) }

    func makeNSView(context: Context) -> NSPopUpButton {
        let button = SnugPopUpButton()
        button.target = context.coordinator
        button.action = #selector(Coordinator.choose)
        button.setAccessibilityLabel(String(localized: "Font"))

        button.menu?.addItem(item(String(localized: "System"), in: .monospacedSystemFont(ofSize: 13, weight: .regular)))
        button.menu?.addItem(.separator())
        for family in Self.families {
            let font = NSFontManager.shared.font(withFamily: family, traits: [], weight: 5, size: 13)
            let item = item(family, in: font ?? .systemFont(ofSize: 13))
            item.representedObject = family
            button.menu?.addItem(item)
        }
        return button
    }

    func updateNSView(_ button: NSPopUpButton, context: Context) {
        context.coordinator.fontName = $fontName
        let index = fontName.map { button.indexOfItem(withRepresentedObject: $0) } ?? 0
        button.selectItem(at: max(index, 0))
        button.invalidateIntrinsicContentSize()
    }

    private func item(_ title: String, in font: NSFont) -> NSMenuItem {
        let item = NSMenuItem()
        item.attributedTitle = NSAttributedString(string: title, attributes: [.font: font])
        return item
    }

    /// Without the symbol and Braille fonts, which have one width too but no letters.
    private static let families: [String] = {
        let names = NSFontManager.shared.availableFontNames(with: .fixedPitchFontMask) ?? []
        let families = names.compactMap { name -> String? in
            guard let font = NSFont(name: name, size: 13), font.coveredCharacterSet.isSuperset(of: .init(charactersIn: "az09{}")),
                  let family = font.familyName, !family.hasPrefix(".")
            else { return nil }
            return family
        }
        return Set(families).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }()

    /// As wide as the chosen name, like the other menus here, not as the longest one in the list.
    private final class SnugPopUpButton: NSPopUpButton {
        override var intrinsicContentSize: NSSize {
            var size = super.intrinsicContentSize
            if let title = selectedItem?.attributedTitle { size.width = ceil(title.size().width) + 42 }
            return size
        }
    }

    final class Coordinator: NSObject {
        var fontName: Binding<String?>

        init(fontName: Binding<String?>) {
            self.fontName = fontName
        }

        @objc func choose(_ button: NSPopUpButton) {
            fontName.wrappedValue = button.selectedItem?.representedObject as? String
        }
    }
}

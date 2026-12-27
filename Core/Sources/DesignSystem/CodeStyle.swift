import CoreText
import SwiftUI

/// How the person wants code set: the typeface, its size, and how changes are laid out. The
/// colours are the palette's.
public struct CodeStyle: Hashable, Sendable {
    public static let sizes = 9.0...24.0
    public static let tabWidths = 1...8

    /// The name of a font family, or nil for the system's monospaced font.
    public var fontName: String?
    public var size = 12.5 {
        didSet { size = min(max(size, Self.sizes.lowerBound), Self.sizes.upperBound) }
    }
    public var tabWidth = 4 {
        didSet { tabWidth = min(max(tabWidth, Self.tabWidths.lowerBound), Self.tabWidths.upperBound) }
    }
    /// The old and the new code side by side.
    public var isSplit = false
    public var showsWordChanges = true

    public init() {}

    public var font: Font { font(scaledBy: 1) }

    /// For what goes with the code but is quieter, such as line numbers.
    public func font(scaledBy scale: Double) -> Font {
        installedFont(size: size * scale) ?? .system(size: size * scale, design: .monospaced)
    }

    /// Nil when the family is gone: someone may have removed it since choosing it, and CoreText
    /// would quietly answer with a font whose letters don't line up.
    private func installedFont(size: Double) -> Font? {
        guard let fontName else { return nil }

        let family = [kCTFontFamilyNameAttribute: fontName] as CFDictionary
        let font = CTFontCreateWithFontDescriptor(CTFontDescriptorCreateWithAttributes(family), size, nil)
        return CTFontCopyFamilyName(font) as String == fontName ? Font(font) : nil
    }
}

/// Where the style is kept, so a menu can change it as well as Settings.
public enum CodeStylePreference {
    public static let fontName = "codeFont"
    public static let size = "codeSize"
    public static let tabWidth = "tabWidth"
    public static let isSplit = "splitDiff"
    public static let showsWordChanges = "wordChanges"

    public static func changeSize(by points: Double) {
        let size = UserDefaults.standard.object(forKey: size) as? Double ?? CodeStyle().size
        UserDefaults.standard.set(min(max(size + points, CodeStyle.sizes.lowerBound), CodeStyle.sizes.upperBound), forKey: self.size)
    }

    public static func resetSize() { UserDefaults.standard.removeObject(forKey: size) }
}

extension EnvironmentValues {
    @Entry public var codeStyle = CodeStyle()
}

extension View {
    /// Applies the code style the person picked.
    public func usesPreferredCodeStyle() -> some View {
        modifier(PreferredCodeStyle())
    }
}

private struct PreferredCodeStyle: ViewModifier {
    private static let standard = CodeStyle()

    @AppStorage(CodeStylePreference.fontName) private var fontName: String?
    @AppStorage(CodeStylePreference.size) private var size = Self.standard.size
    @AppStorage(CodeStylePreference.tabWidth) private var tabWidth = Self.standard.tabWidth
    @AppStorage(CodeStylePreference.isSplit) private var isSplit = Self.standard.isSplit
    @AppStorage(CodeStylePreference.showsWordChanges) private var showsWordChanges = Self.standard.showsWordChanges

    func body(content: Content) -> some View {
        content.environment(\.codeStyle, style)
    }

    private var style: CodeStyle {
        var style = CodeStyle()
        style.fontName = fontName
        style.size = size
        style.tabWidth = tabWidth
        style.isSplit = isSplit
        style.showsWordChanges = showsWordChanges
        return style
    }
}

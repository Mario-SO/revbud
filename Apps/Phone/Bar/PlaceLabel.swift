import DesignSystem
import SwiftUI

/// Where the reader is: the file, and the function if there is room.
struct PlaceLabel: View {
    let place: ReadingSession.Place?

    private static let spacing: CGFloat = 7
    private static let padding: CGFloat = 16
    private static let nameFont = UIFont.systemFont(ofSize: 14, weight: .semibold)
    private static let entryFont = UIFont.systemFont(ofSize: 13, weight: .regular)

    var body: some View {
        HStack(spacing: Self.spacing) {
            Text(Self.name(of: place)).font(Font(Self.nameFont)).foregroundStyle(.palette(\.text)).truncationMode(.middle).layoutPriority(1)
            if let entry = Self.entry(of: place) {
                Text(entry).font(Font(Self.entryFont)).foregroundStyle(.palette(\.secondaryText)).truncationMode(.tail)
            }
        }
        .lineLimit(1)
        .padding(.horizontal, Self.padding)
        .contentTransition(.opacity)
        .animation(.easeOut(duration: 0.15), value: place)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Shows the tools")
    }

    /// The glass is as wide as the words, and has to know before they are drawn.
    static func width(of place: ReadingSession.Place?, atMost widest: CGFloat) -> CGFloat {
        func width(_ text: String, _ font: UIFont) -> CGFloat { (text as NSString).size(withAttributes: [.font: font]).width.rounded(.up) }
        let entry = entry(of: place).map { width($0, entryFont) + spacing } ?? 0
        return min(max(width(name(of: place), nameFont) + entry + 2 * padding + 1, 84), widest)
    }

    private static func name(of place: ReadingSession.Place?) -> String {
        place.map { String($0.path.split(separator: "/").last ?? "") } ?? "No files"
    }

    private static func entry(of place: ReadingSession.Place?) -> String? { place?.entry.flatMap { $0.isNamed ? $0.title : nil } }
}

import Appearance
import DesignSystem
import SwiftUI

/// A panel near the top of the diff, which fades back behind it. A click outside closes it.
///
/// It comes and goes without any animation: people open it hundreds of times a day, and they
/// are already typing.
struct PanelOverDiff<Content: View>: View {
    let width: CGFloat
    let close: () -> Void
    @ViewBuilder let content: Content

    @Environment(\.palette) private var palette

    private let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)

    var body: some View {
        ZStack(alignment: .top) {
            Rectangle()
                .fill(.palette(\.surface).opacity(0.55))
                .contentShape(.rect)
                .onTapGesture(perform: close)
                .accessibilityHidden(true)

            content
                .frame(maxWidth: width)
                .background(.palette(\.raised))
                .clipShape(shape)
                .overlay { shape.strokeBorder(.palette(\.text).opacity(palette.isDark ? 0.14 : 0.1)).allowsHitTesting(false) }
                .background {
                    shape
                        .fill(.palette(\.raised))
                        .shadow(color: .black.opacity(palette.isDark ? 0.45 : 0.18), radius: 24, y: 10)
                }
                .padding(.horizontal, 16)
                .padding(.top, WindowLayout.headerHeight + 12)
                .padding(.bottom, 16)
                .accessibilityAddTraits(.isModal)
        }
        .transaction { $0.animation = nil }
    }
}

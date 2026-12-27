import DesignSystem
import SwiftUI

/// A page beside the code: what it is about, and then what to do. It scrolls where the window is
/// too low for it.
struct TourColumn<Content: View>: View {
    private let title: LocalizedStringKey
    private let introduction: LocalizedStringKey
    private let content: Content

    init(_ title: LocalizedStringKey, _ introduction: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.title = title
        self.introduction = introduction
        self.content = content()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(title)
                        .font(.system(size: 27, weight: .bold))
                        .tracking(-0.4)
                        .accessibilityAddTraits(.isHeader)
                        .arrives(0)
                    Text(introduction)
                        .font(.system(size: 14))
                        .lineSpacing(3)
                        .foregroundStyle(.palette(\.secondaryText))
                        .arrives(1)
                }
                .fixedSize(horizontal: false, vertical: true)
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 28)
            .padding(.top, 30)
            // Clear of the buttons that float at the bottom.
            .padding(.bottom, 96)
            .slimScrollBar()
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

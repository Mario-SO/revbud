import DesignSystem
import Reviews
import SwiftUI

/// Puts the conversation to the right of the panes, or over them where they would get too narrow to
/// read. Its edge can be dragged.
struct WithConversation<Panes: View>: View {
    let review: Review
    @ViewBuilder let panes: Panes

    @AppStorage(ReadingPreference.isConversationShown) private var isShown = false
    @AppStorage(ReadingPreference.conversationWidth) private var width = 340.0
    @State private var widthBeforeDrag: Double?
    @State private var room: CGFloat = .infinity

    private static var widths: ClosedRange<Double> { 260...560 }
    private static var narrowestCode: CGFloat { 340 }

    var body: some View {
        let width = min(width, max(Self.widths.lowerBound, room * 0.45))
        let isBeside = room - width - WindowLayout.margin >= Self.narrowestCode

        panes
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.trailing, isShown && isBeside ? width + WindowLayout.margin : 0)
            .overlay(alignment: .trailing) {
                if isShown {
                    ConversationPanel(review: review)
                        .frame(width: width)
                        .shadow(color: .black.opacity(isBeside ? 0 : 0.25), radius: 18)
                        .overlay(alignment: .leading) { handle.offset(x: -WindowLayout.margin) }
                }
            }
            .onGeometryChange(for: CGFloat.self, of: \.size.width) { room = $0 }
    }

    private var handle: some View {
        Color.clear
            .frame(width: WindowLayout.margin)
            .contentShape(.rect)
            .pointerStyle(.columnResize)
            .keepsWindowStill()
            .gesture(
                DragGesture(coordinateSpace: .global)
                    .onChanged { drag in
                        let start = widthBeforeDrag ?? width
                        widthBeforeDrag = start
                        width = min(max(start - drag.translation.width, Self.widths.lowerBound), Self.widths.upperBound)
                    }
                    .onEnded { _ in widthBeforeDrag = nil }
            )
    }
}

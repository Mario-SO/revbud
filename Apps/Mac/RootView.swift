import DesignSystem
import Reviews
import SwiftUI

/// Shows the review on the desk, or a place to open one.
struct RootView: View {
    @Environment(ReviewDesk.self) private var desk

    var body: some View {
        Group {
            if let review = desk.review {
                ReviewView(review: review).id(review.id)
            } else {
                OpeningView()
            }
        }
        .background(.palette(\.surface))
        .hidesTitleBar()
        .task { await desk.resume() }
    }
}

import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// Appears under the thumb once lines are marked.
struct SelectionBar: View {
    let review: Review

    @Environment(Markup.self) private var markup

    var body: some View {
        if let passage {
            HStack {
                Text("^[\(passage.lines.count) line](inflect: true)")
                    .contentTransition(.numericText())
                Button("Cancel") { markup.clear() }
                Spacer()
                Button("Comment") { markup.beginComment(in: review) }
                    .buttonStyle(.mainAction)
                    .buttonBorderShape(.capsule)
            }
            .padding(.leading, 18)
            .padding(.trailing, 6)
            .frame(minHeight: 52)
            .glassEffect(.regular, in: .capsule)
            .padding(.horizontal)
        }
    }

    private var passage: Passage? {
        guard let selection = markup.selection else { return nil }
        return review.pullRequest.file(at: selection.path).flatMap(selection.passage(in:))
    }
}

import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// One field in the middle of the page, with past reviews as cards below it.
struct OpeningView: View {
    @Environment(ReviewDesk.self) private var desk
    @State private var text = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 40) {
                linkField.frame(maxWidth: 560)
                if !desk.recentReviews.isEmpty { recentReviews }
            }
            .padding(40)
            .containerRelativeFrame(.vertical) { height, _ in height * 0.8 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxWidth: .infinity)
        .background(.palette(\.background))
    }

    private var linkField: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                TextField("Paste a pull request link", text: $text)
                    .font(.title3)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .onSubmit(open)

                if case .opening = desk.activity {
                    ProgressView()
                } else {
                    PasteButton(payloadType: String.self) { pasted in
                        text = pasted.first ?? ""
                        open()
                    }
                    .labelStyle(.titleOnly)
                    .buttonBorderShape(.capsule)
                    .tint(PaletteStyle.palette(\.pen))
                }
            }
            .padding(.leading, 22)
            .padding(.trailing, 12)
            .frame(minHeight: 60)
            .background(.palette(\.raised), in: .capsule)

            if let problem = desk.problem {
                Text(problem.reason.explanation)
                    .foregroundStyle(.palette(\.removed))
                    .padding(.horizontal, 22)
            }
        }
    }

    private var recentReviews: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 16)], spacing: 16) {
            ForEach(desk.recentReviews.prefix(9)) { review in
                Button { open(review.id) } label: { RecentReviewCard(review: review) }
                    .buttonStyle(.plain)
                    .hoverEffect(.lift)
            }
        }
        .frame(maxWidth: 900)
    }

    private func open() {
        if let link = PullRequestLink(text) { open(link) }
    }

    private func open(_ link: PullRequestLink) {
        Task { await desk.open(link) }
    }
}

private struct RecentReviewCard: View {
    let review: Review

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(review.pullRequest.title)
                .font(.headline)
                .foregroundStyle(.palette(\.text))
                .lineLimit(2, reservesSpace: true)
            Text(review.id.description)
            Text("^[\(review.comments.count) comment](inflect: true)")
        }
        .font(.subheadline)
        .foregroundStyle(.palette(\.secondaryText))
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.palette(\.raised), in: .rect(cornerRadius: 20))
        .contentShape(.hoverEffect, .rect(cornerRadius: 20))
    }
}

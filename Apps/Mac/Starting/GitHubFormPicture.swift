import DesignSystem
import SwiftUI

/// What GitHub's form for a token looks like, marked the way revbud marks code: the parts with a
/// number are left to do. Everything else is filled in by the link.
struct GitHubFormPicture: View {
    @AppStorage(PostingPreference.isOnKey) private var postsReviews = PostingPreference.startsOn

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                Text("What you will see on GitHub")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.palette(\.secondaryText))
                    .arrives(2)

                part("Token name") { field(postsReviews ? "revbud, posting" : "revbud") }
                    .arrives(3)
                part("Resource owner") { field("You, or the organization you named") }
                    .arrives(4)

                marked(1, "Choose all, or only some. GitHub starts with public ones.") {
                    part("Repository access") {
                        VStack(alignment: .leading, spacing: 9) {
                            choice("Public repositories", isChosen: false)
                            choice("All repositories", isChosen: true)
                            choice("Only select repositories", isChosen: false)
                        }
                    }
                }
                .arrives(5)

                part("Permissions") {
                    VStack(alignment: .leading, spacing: 7) {
                        permission("Contents", "Read-only")
                        permission("Pull requests", postsReviews ? "Read and write" : "Read-only")
                        permission("Actions", "Read-only")
                        permission("Commit statuses", "Read-only")
                    }
                }
                .arrives(6)

                marked(2, "Then copy the token. GitHub shows it only once.") {
                    Text("Generate token")
                        .font(.system(size: 13, weight: .semibold))
                        .padding(.horizontal, 14)
                        .frame(height: 32)
                        .background(.palette(\.text).opacity(0.12), in: .rect(cornerRadius: 7))
                }
                .arrives(7)
            }
            .frame(maxWidth: 460, alignment: .leading)
            .padding(.horizontal, 36)
            .padding(.vertical, 40)
            .frame(maxWidth: .infinity)
            .slimScrollBar()
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(.palette(\.background))
        .accessibilityElement(children: .combine)
    }

    private func part(_ title: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(title).font(.system(size: 13, weight: .semibold))
            content()
        }
    }

    private func field(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundStyle(.palette(\.secondaryText))
            .padding(.horizontal, 10)
            .frame(maxWidth: 300, minHeight: 30, alignment: .leading)
            .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(.palette(\.text).opacity(0.18)) }
    }

    private func choice(_ title: LocalizedStringKey, isChosen: Bool) -> some View {
        HStack(spacing: 8) {
            Circle()
                .strokeBorder(.palette(\.text).opacity(isChosen ? 1 : 0.35), lineWidth: isChosen ? 4.5 : 1)
                .frame(width: 14, height: 14)
            Text(title)
                .fontWeight(isChosen ? .semibold : .regular)
                .foregroundStyle(.palette(isChosen ? \.text : \.secondaryText))
        }
        .font(.system(size: 13))
    }

    private func permission(_ name: LocalizedStringKey, _ access: LocalizedStringKey) -> some View {
        HStack {
            Text(name)
            Spacer()
            Text(access)
        }
        .font(.system(size: 12.5))
        .foregroundStyle(.palette(\.secondaryText))
        .frame(maxWidth: 300)
    }

    /// A bracket beside it that ends in a comment, as in a review.
    private func marked(_ number: Int, _ words: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            content()
            HStack(spacing: 8) {
                CommentNumber(number)
                Text(words).font(.system(size: 13.5))
            }
        }
        .overlay(alignment: .topLeading) { DrawnBracket().padding(.leading, -20).padding(.bottom, 8) }
    }
}

/// The bracket, drawn from its top to the number at its end.
private struct DrawnBracket: View {
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var isDrawn = false

    var body: some View {
        Outline()
            .trim(from: 0, to: isDrawn || reducesMotion ? 1 : 0)
            .stroke(.palette(\.pen), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            .frame(width: 18)
            .onAppear { withAnimation(.smooth(duration: 0.7).delay(0.75)) { isDrawn = true } }
    }

    private nonisolated struct Outline: Shape {
        func path(in rect: CGRect) -> Path {
            Path { path in
                path.move(to: CGPoint(x: rect.minX + 9, y: rect.minY))
                path.addArc(
                    tangent1End: CGPoint(x: rect.minX, y: rect.minY), tangent2End: CGPoint(x: rect.minX, y: rect.maxY), radius: 4
                )
                path.addArc(
                    tangent1End: CGPoint(x: rect.minX, y: rect.maxY), tangent2End: CGPoint(x: rect.maxX, y: rect.maxY), radius: 7
                )
                path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            }
        }
    }
}

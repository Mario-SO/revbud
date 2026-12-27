import SwiftUI

/// A comment's number. It is the same in the diff, the file list and the prompt.
public struct CommentNumber: View {
    private let number: Int
    private let isDraft: Bool
    private let isCurrent: Bool

    @ScaledMetric(relativeTo: .caption2) private var size = CommentNumber.size

    fileprivate static let size: CGFloat = 18

    /// - Parameters:
    ///   - isDraft: Draws the number as an outline, for a comment that is not saved yet.
    ///   - isCurrent: Draws a line around it, for the one the cursor is on among many.
    public init(_ number: Int, isDraft: Bool = false, isCurrent: Bool = false) {
        self.number = number
        self.isDraft = isDraft
        self.isCurrent = isCurrent
    }

    public var body: some View {
        Text(number, format: .number)
            .font(.caption2.bold().monospacedDigit())
            .foregroundStyle(.palette(isDraft ? \.pen : \.onPen))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 4)
            .frame(minWidth: size, minHeight: size)
            .background {
                if isDraft {
                    shape.strokeBorder(.palette(\.pen), lineWidth: 1.5)
                } else {
                    shape.fill(.palette(\.pen))
                }
            }
            .background {
                if isCurrent {
                    shape(growingBy: 3).strokeBorder(.palette(\.text).opacity(0.7), lineWidth: 1.5).padding(-3)
                }
            }
            .accessibilityLabel("Comment \(number)")
    }

    private var shape: some InsettableShape { shape(growingBy: 0) }

    /// Round, with one corner that points at the lines it belongs to.
    private func shape(growingBy margin: CGFloat) -> some InsettableShape {
        let radius = size / 2 + margin
        return UnevenRoundedRectangle(
            topLeadingRadius: radius, bottomLeadingRadius: 4 + margin,
            bottomTrailingRadius: radius, topTrailingRadius: radius
        )
    }
}

/// A comment's number at the end of the bracket around the lines above it. Place it at the
/// leading edge and the top of the comment, so the bracket has no gap.
public struct TiedCommentNumber: View {
    private let number: Int
    private let isDraft: Bool
    private let isCurrent: Bool
    private let tieLength: CGFloat

    @ScaledMetric(relativeTo: .caption2) private var size = CommentNumber.size

    private let inset: CGFloat = 11

    public init(_ number: Int, isDraft: Bool = false, isCurrent: Bool = false, tieLength: CGFloat) {
        self.number = number
        self.isDraft = isDraft
        self.isCurrent = isCurrent
        self.tieLength = tieLength
    }

    public var body: some View {
        CommentNumber(number, isDraft: isDraft, isCurrent: isCurrent)
            .padding(.top, inset)
            .padding(.leading, tieLength)
            .background(alignment: .leading) {
                BracketTie(lineWidth: stage.lineWidth, turn: inset + size / 2)
                    .stroke(.palette(\.pen), lineWidth: stage.lineWidth)
                    .opacity(stage.opacity)
                    .frame(width: tieLength)
            }
    }

    private var stage: LineMark.Stage { isDraft ? .current : .saved }
}

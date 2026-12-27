import SwiftUI

/// Puts code beside its indent, so a line that is too long goes on under its own start and not
/// under the line numbers. In a narrow pane a deep indent gives way to the code.
struct HangingIndent: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let indent = indentWidth(in: proposal.width, subviews: subviews)
        let code = subviews[1].sizeThatFits(codeProposal(in: proposal.width, after: indent))
        return CGSize(width: indent + code.width, height: code.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let indent = indentWidth(in: proposal.width, subviews: subviews)
        subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(width: indent, height: nil))
        subviews[1].place(
            at: CGPoint(x: bounds.minX + indent, y: bounds.minY),
            proposal: codeProposal(in: proposal.width, after: indent)
        )
    }

    func explicitAlignment(
        of guide: VerticalAlignment,
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) -> CGFloat? {
        let indent = indentWidth(in: proposal.width, subviews: subviews)
        return bounds.minY + subviews[1].dimensions(in: codeProposal(in: proposal.width, after: indent))[guide]
    }

    /// - Parameter width: What the line may take up, which is more than it does when it is short.
    private func indentWidth(in width: CGFloat?, subviews: Subviews) -> CGFloat {
        min(subviews[0].sizeThatFits(.unspecified).width, (width ?? .infinity) * 0.4)
    }

    private func codeProposal(in width: CGFloat?, after indent: CGFloat) -> ProposedViewSize {
        ProposedViewSize(width: width.map { max($0 - indent, 0) }, height: nil)
    }
}

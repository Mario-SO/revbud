import Appearance
import DesignSystem
import PullRequests
import UIKit

/// One line of code. It is painted, because a view for each of thousands of lines is slow to scroll.
final class LineCell: UITableViewCell {
    static let identifier = "line"

    struct Content {
        let line: DiffLine
        let paper: CodePaper
        let highlights: SyntaxHighlights
        let changes: [Range<Int>]
        let mark: LineMark?
        let aim: Aim?
    }

    /// For a line that a comment would be about.
    struct Aim: Equatable {
        let isFirst: Bool
        let isLast: Bool
    }

    private let sheet = LineSheet()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear
        sheet.frame = contentView.bounds
        sheet.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        contentView.addSubview(sheet)
        isAccessibilityElement = true
        accessibilityHint = "Marks this statement"
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("Made in code") }

    func show(_ content: Content) {
        sheet.content = content
        let line = content.line
        accessibilityLabel = "Line \(line.newNumber ?? line.oldNumber ?? 0), \(line.text.isEmpty ? "empty" : line.text)"
        accessibilityValue = switch line.kind {
        case .unchanged: ""
        case .added: "Added"
        case .removed: "Removed"
        }
        accessibilityTraits = content.mark?.stage == .current ? [.button, .selected] : .button
    }
}

private final class LineSheet: UIView {
    var content: LineCell.Content? { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentMode = .redraw
        isUserInteractionEnabled = false
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("Made in code") }

    override func draw(_ rect: CGRect) {
        guard let content, let context = UIGraphicsGetCurrentContext() else { return }
        let (line, paper) = (content.line, content.paper)
        let palette = paper.palette

        func fill(_ color: HexColor, opacity: Double = 1) {
            context.setFillColor(.of(color, opacity: opacity))
            context.fill(bounds)
        }
        fill(palette.background)
        let ink = switch line.kind {
        case .unchanged: palette.secondaryText
        case .added: palette.added
        case .removed: palette.removed
        }
        // The same as in `LineBackground`.
        if line.kind != .unchanged { fill(ink, opacity: 0.12) }
        if content.mark?.stage == .current { fill(palette.pen, opacity: 0.17) }

        if let number = line.newNumber ?? line.oldNumber {
            let text = String(number) as NSString
            let look: [NSAttributedString.Key: Any] = [.font: paper.numberFont, .foregroundColor: UIColor(cgColor: .of(ink))]
            let baseline = CodePaper.lineMargin + paper.type.ascent
            text.draw(
                at: CGPoint(x: paper.gutter - 9 - text.size(withAttributes: look).width, y: baseline - paper.numberFont.ascender),
                withAttributes: look
            )
        }

        context.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        TypesetCode(line, in: content.highlights, changes: content.changes, matches: [], type: paper.type, width: paper.codeWidth)
            .draw(at: CGPoint(x: paper.gutter, y: CodePaper.lineMargin), in: context)

        if let mark = content.mark {
            mark.paintBracket(beside: bounds, in: palette.pen, on: context)
        } else if let aim = content.aim {
            // Only dashes, because nothing is marked yet.
            context.setLineDash(phase: 0, lengths: [4, 4])
            LineMark(.saved, opens: aim.isFirst, closes: aim.isLast).paintBracket(beside: bounds, in: palette.pen, on: context)
        }
    }
}

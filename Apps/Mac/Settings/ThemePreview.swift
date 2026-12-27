import Appearance
import DesignSystem
import SwiftUI

/// revbud in miniature: the sidebar on the window's surface, and a pane with a change and a
/// comment on it. It is drawn in whatever palette is in the environment.
struct ThemePreview: View {
    private let lineHeight: CGFloat = 11
    private let gutter: CGFloat = 13

    var body: some View {
        HStack(spacing: 5) {
            sidebar
            pane
        }
        .padding(5)
        .frame(maxWidth: .infinity)
        .frame(height: 76)
        .background(.palette(\.surface))
        .accessibilityHidden(true)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach([15.0, 19, 12, 17], id: \.self) { width in
                Capsule()
                    .fill(.palette(\.secondaryText).opacity(0.55))
                    .frame(width: width, height: 2.5)
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 8)
        .frame(width: 20, alignment: .leading)
    }

    private var pane: some View {
        VStack(alignment: .leading, spacing: 0) {
            line([("func ", .keyword), ("send", .function), ("(", .punctuation), ("_ ", nil), ("job", .property), (")", .punctuation)])
            line([("  post(", nil), ("job", .property), (")", nil)], change: .palette(\.removed))
            line([("  retry(", nil), ("3", .number), (", ", nil), ("\"job\"", .string), (")", nil)], change: .palette(\.added))
            comment
        }
        .padding(.top, 5)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .overlay(alignment: .topLeading) { bracket }
        .background(.palette(\.background))
        .clipShape(.rect(cornerRadius: 5, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(.palette(\.text).opacity(0.1), lineWidth: 0.5) }
    }

    private func line(
        _ pieces: [(String, SyntaxRole?)], change: PaletteStyle? = nil
    ) -> some View {
        HStack(spacing: 0) {
            ForEach(pieces.indices, id: \.self) { index in
                Piece(text: pieces[index].0, role: pieces[index].1)
            }
        }
        .font(.system(size: 7.5, weight: .medium, design: .monospaced))
        .fixedSize()
        .padding(.leading, gutter)
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: lineHeight, maxHeight: lineHeight, alignment: .leading)
        .background { if let change { Rectangle().fill(change).opacity(0.16) } }
    }

    private var comment: some View {
        HStack(spacing: 4) {
            Text(verbatim: "1")
                .font(.system(size: 7, weight: .bold))
                .foregroundStyle(.palette(\.onPen))
                .frame(width: 11, height: 11)
                .background(.palette(\.pen), in: UnevenRoundedRectangle(
                    topLeadingRadius: 5.5, bottomLeadingRadius: 2.5, bottomTrailingRadius: 5.5, topTrailingRadius: 5.5
                ))
            VStack(alignment: .leading, spacing: 3) {
                Capsule().fill(.palette(\.text).opacity(0.75)).frame(width: 46, height: 2.5)
                Capsule().fill(.palette(\.secondaryText).opacity(0.6)).frame(width: 30, height: 2.5)
            }
        }
        .padding(.top, 6)
        .padding(.leading, gutter)
    }

    /// From the changed lines down to the comment's number.
    private var bracket: some View {
        Path { path in
            let top = 5 + lineHeight + 0.75
            let bottom = 5 + lineHeight * 3 + 6 + 5.5

            path.move(to: CGPoint(x: 8, y: top))
            path.addArc(tangent1End: CGPoint(x: 5, y: top), tangent2End: CGPoint(x: 5, y: bottom), radius: 2)
            path.addArc(tangent1End: CGPoint(x: 5, y: bottom), tangent2End: CGPoint(x: gutter, y: bottom), radius: 3)
            path.addLine(to: CGPoint(x: gutter, y: bottom))
        }
        .stroke(.palette(\.pen), lineWidth: 1.5)
    }
}

private struct Piece: View {
    let text: String
    let role: SyntaxRole?

    @Environment(\.palette) private var palette

    var body: some View {
        Text(verbatim: text).foregroundStyle(Color(role.map(palette.color(for:)) ?? palette.text))
    }
}

import DesignSystem
import PullRequests
import Reading
import SwiftUI

/// Stands for lines that aren't shown, and shows them. The arrows add some at the end they are
/// at; the words show them all.
struct GapRow: View {
    let gap: Gap
    let path: String

    @Environment(ReadingSession.self) private var session
    @Environment(\.gutter) private var gutter
    @Environment(\.codeStyle) private var codeStyle
    @State private var isHovered = false

    static let height: CGFloat = 28
    /// Where showing a few says as much as showing all.
    private static let few = 24

    private var isShort: Bool { gap.count.map { $0 <= Self.few } ?? false }

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 0) {
                if isShort {
                    arrow("chevron.up.chevron.down", "Show these lines", from: nil)
                } else {
                    if gap.start > 1 { arrow("chevron.down", "Show more below the lines above", from: .start) }
                    if gap.count != nil, gap.context != nil || !isAtEnd { arrow("chevron.up", "Show more above the lines below", from: .end) }
                }
            }
            .frame(width: gutter.width - gutter.sign, alignment: .center)
            .frame(width: gutter.width, alignment: .leading)

            Button { session.open(gap, in: path) } label: {
                HStack(spacing: 10) {
                    Text(title)
                        .foregroundStyle(.palette(isHovered ? \.text : \.secondaryText))
                        .fixedSize()
                    if let context = gap.context {
                        Text(context)
                            .font(codeStyle.font(scaledBy: 0.86))
                            .foregroundStyle(.palette(\.secondaryText).opacity(0.8))
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    if session.arriving.contains(path) { ProgressView().controlSize(.mini) }
                }
                .frame(maxWidth: .infinity, minHeight: Self.height, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .focusable(false)
            .onHover { isHovered = $0 }
            .help(gap.count == nil ? "Show the rest of the file" : "Show all of them")
        }
        .font(.system(size: 11.5).monospacedDigit())
        .padding(.trailing, 10)
        .background(.palette(\.raised).opacity(isHovered ? 1 : 0.6))
    }

    private var isAtEnd: Bool {
        guard let last = session.reader.pullRequest.file(at: path)?.hunks.last?.lines.last?.newNumber else { return false }
        return gap.start > last
    }

    private var title: LocalizedStringKey {
        gap.count.map { "^[\($0) unchanged line](inflect: true)" } ?? "Rest of the file"
    }

    private func arrow(_ symbol: String, _ title: LocalizedStringKey, from edge: GapEdge?) -> some View {
        GapArrow(title: title, symbol: symbol) { session.open(gap, in: path, from: edge) }
    }
}

private struct GapArrow: View {
    let title: LocalizedStringKey
    let symbol: String
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(title, systemImage: symbol, action: action)
            .labelStyle(.iconOnly)
            .font(.system(size: 9, weight: .bold))
            .foregroundStyle(.palette(isHovered ? \.text : \.secondaryText))
            .frame(width: 22, height: 20)
            .background(.palette(\.text).opacity(isHovered ? 0.1 : 0), in: .rect(cornerRadius: 5))
            .contentShape(.rect)
            .buttonStyle(.pressed)
            .focusable(false)
            .onHover { isHovered = $0 }
            .help(title)
    }
}

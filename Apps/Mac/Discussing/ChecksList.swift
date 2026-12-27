import DesignSystem
import PullRequests
import SwiftUI

/// The checks, the ones that need someone first. The ones that passed are one line until asked for.
struct ChecksList: View {
    let checks: [Check]

    @State private var showsAll = false

    var body: some View {
        let open = checks.filter { [.failed, .needsAction, .running].contains($0.state) }
        let settled = checks.filter { !open.contains($0) }

        VStack(alignment: .leading, spacing: 2) {
            ForEach(open.indices, id: \.self) { CheckRow(check: open[$0]) }
            if !settled.isEmpty {
                FoldButton(title: settled.announcement, isOpen: showsAll) { showsAll.toggle() }
                    .font(.system(size: 12.5))
                    .padding(.vertical, 4)
                    .padding(.leading, 5)
                if showsAll { ForEach(settled.indices, id: \.self) { CheckRow(check: settled[$0]) } }
            }
        }
    }
}

private struct CheckRow: View {
    let check: Check

    @Environment(\.openURL) private var openURL
    @State private var isHovered = false

    var body: some View {
        Button { if let url = check.url { openURL(url) } } label: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                CheckSymbol(state: check.state)
                VStack(alignment: .leading, spacing: 1) {
                    Text(check.name).lineLimit(1).truncationMode(.middle)
                    if let detail = check.detail, check.state != .passed {
                        Text(detail)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.palette(\.secondaryText))
                            .lineLimit(2)
                    }
                }
                Spacer(minLength: 0)
                if check.url != nil {
                    Image(systemName: "arrow.up.forward")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.palette(\.secondaryText))
                        .opacity(isHovered ? 1 : 0)
                }
            }
            .font(.system(size: 12.5))
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .background(.palette(\.text).opacity(isHovered && check.url != nil ? 0.06 : 0), in: .rect(cornerRadius: 6))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .focusable(false)
        .onHover { isHovered = $0 }
        .help(check.name)
    }
}

/// A state as a shape and a colour, so that it can be told without either.
struct CheckSymbol: View {
    let state: Check.State

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: 13)
            .accessibilityLabel(label)
    }

    private var symbol: String {
        switch state {
        case .failed: "xmark.circle.fill"
        case .needsAction: "exclamationmark.circle.fill"
        case .running: "circle.dotted"
        case .passed: "checkmark.circle.fill"
        case .skipped: "minus.circle"
        }
    }

    private var color: PaletteStyle {
        switch state {
        case .failed, .needsAction: .palette(\.removed)
        case .passed: .palette(\.added)
        case .running, .skipped: .palette(\.secondaryText)
        }
    }

    private var label: String {
        switch state {
        case .failed: "Failed"
        case .needsAction: "Waiting for someone"
        case .running: "Running"
        case .passed: "Passed"
        case .skipped: "Skipped"
        }
    }
}

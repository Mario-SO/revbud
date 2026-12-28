import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// Takes a link to a pull request, pasted or typed, and opens it.
struct LinkField: View {
    @Environment(ReviewDesk.self) private var desk
    @FocusState private var isFocused: Bool
    @State private var text = ""

    private var link: PullRequestLink? { PullRequestLink(text) }

    private var isOpening: Bool { if case .opening = desk.activity { true } else { false } }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "link").foregroundStyle(.palette(\.secondaryText))
            TextField("Pull request link", text: $text)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.go)
                .focused($isFocused)
                .onSubmit(open)
                .tint(PaletteStyle.palette(\.pen))
                .foregroundStyle(.palette(\.text))
            end
        }
        .padding(.leading, 18)
        .padding(.trailing, 6)
        .frame(height: 56)
        .glassEffect(.regular.interactive(), in: .capsule)
        .contentShape(.capsule)
        .onTapGesture { isFocused = true }
        .animation(.easeOut(duration: 0.18), value: isOpening)
        .animation(.easeOut(duration: 0.18), value: text.isEmpty)
        .onChange(of: desk.review?.id) { text = "" }
    }

    @ViewBuilder
    private var end: some View {
        if isOpening {
            ProgressView().frame(width: 44, height: 44).transition(.blurReplace)
        } else if text.isEmpty {
            // The system's own, so that it needs no permission.
            PasteButton(payloadType: String.self) { pasted in
                Task { @MainActor in
                    text = pasted.first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    open()
                }
            }
            .labelStyle(.titleOnly)
            .buttonBorderShape(.capsule)
            .tint(PaletteStyle.palette(\.pen))
            .transition(.blurReplace)
        } else {
            Button("Open", systemImage: "arrow.right", action: open)
                .labelStyle(.iconOnly)
                .buttonStyle(.mainAction)
                .buttonBorderShape(.circle)
                .controlSize(.large)
                .disabled(link == nil)
                .transition(.blurReplace)
        }
    }

    private func open() {
        guard let link else { return }
        isFocused = false
        Task { await desk.open(link) }
    }
}

/// Why it would not open, and what may help.
struct OpeningProblem: View {
    @Environment(ReviewDesk.self) private var desk

    var body: some View {
        if let problem = desk.problem {
            VStack(alignment: .leading, spacing: 12) {
                Text(problem.link.description).font(.subheadline.weight(.semibold))
                Text(problem.reason.explanation).font(.subheadline).foregroundStyle(.palette(\.removed))
                if problem.reason.isAboutAccess { GitHubConnection(owner: problem.link.owner) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 4)
        }
    }
}

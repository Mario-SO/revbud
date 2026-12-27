import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// One field and a paste button. Past reviews appear once there are any.
struct OpeningScreen: View {
    @Environment(ReviewDesk.self) private var desk
    @State private var text = ""

    var body: some View {
        List {
            Group {
                Section {
                    HStack {
                        TextField("Pull request link", text: $text)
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
                } footer: {
                    if let problem = desk.problem {
                        Text(problem.reason.explanation).foregroundStyle(.palette(\.removed))
                    } else if !text.isEmpty, PullRequestLink(text) == nil {
                        Text("That isn’t a GitHub pull request link.")
                    }
                }

                if !desk.recentReviews.isEmpty {
                    Section("Recent") {
                        ForEach(desk.recentReviews) { review in
                            Button { open(review.id) } label: { RecentReviewRow(review: review) }
                        }
                    }
                }
            }
            .raisedRows()
        }
        .onSurface()
        .navigationTitle("revbud")
        .toolbar { SettingsButton() }
    }

    private func open() {
        if let link = PullRequestLink(text) { open(link) }
    }

    private func open(_ link: PullRequestLink) {
        Task { await desk.open(link) }
    }
}

private struct RecentReviewRow: View {
    let review: Review

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(review.pullRequest.title)
                .foregroundStyle(.primary)
                .lineLimit(2)
            Text("\(review.id.description) · ^[\(review.comments.count) comment](inflect: true)")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

private struct SettingsButton: View {
    @State private var isPresented = false

    var body: some View {
        Button("Settings", systemImage: "gearshape") { isPresented = true }
            .sheet(isPresented: $isPresented) {
                NavigationStack {
                    Form { PalettePreference() }
                        .navigationTitle("Settings")
                        .navigationBarTitleDisplayMode(.inline)
                }
                .presentationDetents([.medium])
            }
    }
}

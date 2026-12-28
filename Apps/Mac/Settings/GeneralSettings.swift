import DesignSystem
import SwiftUI

/// Which revbud this is, whether there is a newer one, and the way back to the tour.
struct GeneralSettings: View {
    @Environment(Updater.self) private var updater
    @Environment(Quitting.self) private var quitting
    @AppStorage(TourPreference.isOver) private var isTourOver = false

    var body: some View {
        @Bindable var updater = updater

        Form {
            Section {
                VersionCard()
                if updater.works {
                    SettingSwitch(
                        "Look for new versions every day", "Nothing installs before you say so.",
                        symbol: "calendar.badge.clock", isOn: $updater.looksDaily
                    )
                }
            }
            Section {
                LabeledContent {
                    Button("Take the tour", action: takeTour).disabled(!isTourOver)
                } label: {
                    SettingLabel("Welcome tour", "Marks and keys, on a pull request to practise with.", symbol: "sparkles")
                }
                LabeledContent {
                    Link("Read it", destination: URL(string: "https://revbud.app/changelog")!)
                } label: {
                    SettingLabel("What’s new", "Everything that changed, version by version.", symbol: "list.bullet.rectangle")
                }
            }
        }
    }

    /// It takes the place of the review, so a comment being written comes first.
    private func takeTour() {
        let start = {
            isTourOver = false
            NSApp.windows.first { $0.identifier?.rawValue.hasPrefix("review") == true }?.makeKeyAndOrderFront(nil)
        }
        if let session = quitting.session { session.leaveDraft(then: start) } else { start() }
    }
}

private struct VersionCard: View {
    @Environment(Updater.self) private var updater

    var body: some View {
        HStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 64, height: 64)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("revbud \(version)").font(.title3.bold())
                standing.foregroundStyle(.palette(\.secondaryText))
            }
            Spacer(minLength: 0)
            action
        }
        .padding(.vertical, 4)
    }

    private var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }

    private var standing: Text {
        if !updater.works { return Text("Built on this Mac, so it doesn’t update itself.") }
        if updater.isLooking { return Text("Looking for a new version…") }
        if let version = updater.available { return Text("Version \(version) is ready.") }
        switch updater.answer {
        case .newest: return Text("This is the newest version.")
        case .noAnswer: return Text("Couldn’t find out. Is this Mac online?")
        case nil:
            guard let last = updater.lastLook else { return Text("Hasn’t looked for a new version yet.") }
            return Text("Last looked \(last, format: .relative(presentation: .named)).")
        }
    }

    @ViewBuilder private var action: some View {
        if updater.isLooking {
            ProgressView().controlSize(.small)
        } else if updater.available != nil {
            Button("Update…") { updater.check() }.buttonStyle(.mainAction)
        } else if updater.works {
            Button("Check for updates") { updater.look() }
        }
    }
}

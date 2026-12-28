import DesignSystem
import Reviews
import SwiftUI

struct VoiceSettings: View {
    @Environment(\.dictation) private var dictation
    @AppStorage(Speech.language) private var language: String?
    @State private var languages: [String] = []

    var body: some View {
        Form {
            Group {
                Section {
                    Picker("Language", selection: $language) {
                        Text("This iPhone’s").tag(String?.none)
                        ForEach(sorted, id: \.self) { Text(name(of: $0)).tag(String?.some($0)) }
                    }
                    .pickerStyle(.navigationLink)
                } footer: {
                    Text("The one you review in. The first time, this iPhone downloads what it needs for it.")
                }
                Section {
                    Label("What you say is written down on this iPhone, and never leaves it.", systemImage: "lock")
                    Label("Names in the code are spelled as in the code: say “count attempt” for countAttempt.", systemImage: "character.cursor.ibeam")
                }
                .font(.subheadline)
            }
            .raisedRows()
            .foregroundStyle(.palette(\.text))
        }
        .onSurface()
        .navigationTitle("Voice")
        .navigationBarTitleDisplayMode(.inline)
        .task { languages = await dictation.languages() }
    }

    private var sorted: [String] { languages.sorted { name(of: $0).localizedCompare(name(of: $1)) == .orderedAscending } }

    private func name(of language: String) -> String { Locale.current.localizedString(forIdentifier: language) ?? language }
}

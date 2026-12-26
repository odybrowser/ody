import ODK
import OdyApplication
import SwiftUI

struct SearchSettingsSection: View {
    let preferences: any BrowserContextPreferences
    let openSearchSettings: () -> Void

    private var defaultChoices: [SearchEngine] {
        SearchChoices.offered(
            from: preferences.searchEngines, default: preferences.defaultSearchEngine,
            isPrepopulated: { $0.isPrepopulated })
    }

    var body: some View {
        PreferencesPaneSection {
            PreferenceRow {
                Text("Search engine")
            } control: {
                Picker("Search engine", selection: engine) {
                    ForEach(defaultChoices) { Text($0.name).tag(Optional($0.keyword)) }
                }
                .preferencePopup()
                .disabled(defaultChoices.isEmpty)
            }
            PreferenceRowDivider()
            PreferenceRow {
                Text("Manage search")
            } control: {
                Button("Search Settings…", action: openSearchSettings)
            }
            PreferenceRowDivider()
            PreferenceRow {
                Text("Include search engine suggestions")
            } control: {
                Toggle(
                    "Include search engine suggestions",
                    isOn: Binding {
                        preferences.includesSearchSuggestions
                    } set: {
                        preferences.includesSearchSuggestions = $0
                    }
                )
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
            }
        }
    }

    private var engine: Binding<String?> {
        Binding {
            preferences.defaultSearchEngine?.keyword
        } set: { keyword in
            if let engine = SearchChoices.choice(
                for: keyword, among: preferences.searchEngines, keyword: { $0.keyword })
            {
                preferences.setDefaultSearchEngine(engine)
            }
        }
    }
}

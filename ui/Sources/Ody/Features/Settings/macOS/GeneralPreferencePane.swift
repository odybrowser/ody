import ODK
import OdyAdBlocker
import OdyAnalytics
import OdyApplication
import OdyUpdates
import SwiftUI

struct GeneralPreferencePane: View {
    let adBlocker: AdBlocker
    let analytics: AnalyticsClient
    let keptSites: KeptSites
    let state: PreferencesState
    @Bindable var previews: PreviewPreferences
    @Bindable var softwareUpdate: SoftwareUpdate
    @State private var showsPreviews = false
    let openHelp: (URL) -> Void
    let showProfiles: () -> Void
    @AppStorage(QuitWarning.key) private var warnsBeforeQuitting = QuitWarning.isOnByDefault
    @State private var showsUpdateInfo = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                PreferencesPaneSection {
                    PreferenceRow(height: 36) {
                        HStack(spacing: 4) {
                            Text("Automatically update my Ody")
                            Button {
                                showsUpdateInfo.toggle()
                            } label: {
                                Image(systemName: "info.circle")
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(.secondary)
                            .accessibilityLabel("About automatic updates")
                            .popover(isPresented: $showsUpdateInfo) {
                                Text(
                                    softwareUpdate.hasUpdater
                                        ? "Ody restarts into a downloaded update while you are away from your Mac."
                                        : "Automatic updates are unavailable in this build of Ody."
                                )
                                .padding()
                            }
                        }
                    } control: {
                        Toggle(
                            "Automatically update my Ody",
                            isOn: softwareUpdate.hasUpdater
                                ? $softwareUpdate.shouldAutomaticallyUpdate : .constant(false)
                        )
                        .labelsHidden()
                        .controlSize(.mini)
                        .disabled(!softwareUpdate.hasUpdater)
                    }
                    PreferenceRowDivider()
                    PreferenceToggle(title: "Warn before quitting", isOn: $warnsBeforeQuitting)
                }
                PreferencesPaneSection {
                    PreferenceRow {
                        Text("Previews")
                    } control: {
                        Button("Previews Settings…") { showsPreviews = true }
                    }
                    PreferenceRowDivider()
                    PreferenceRow(height: 48) {
                        Text("Manage your default search engine, Auto-Archive, and downloads in Profile Settings.")
                            .frame(maxWidth: 334, alignment: .leading)
                    } control: {
                        Button("Profile Settings…", action: showProfiles)
                    }
                }
                MemorySaverPreferences(sites: keptSites, profiles: state.profiles) {
                    analytics.feature(.memorySaver)
                }
                AdBlockPreferences(adBlocker: adBlocker, openInfo: openHelp) { analytics.feature(.adBlocker) }
                AnalyticsPreferences(analytics: analytics, openInfo: openHelp)
            }
            .toggleStyle(.switch)
            .padding(.horizontal, 64)
            .padding(.vertical, 20)
        }
        .sheet(isPresented: $showsPreviews) {
            VStack(alignment: .leading, spacing: 16) {
                Text("Show Ody Previews").font(.headline)
                Toggle("Ody Folders", isOn: $previews.folders)
                Toggle("Google Calendar", isOn: $previews.googleCalendar)
                Toggle("Google Mail", isOn: $previews.gmail)
                Toggle("Notion Calendar", isOn: $previews.notionCalendar)
                Toggle("Outlook Calendar", isOn: $previews.outlookCalendar)
                Toggle("Outlook Mail", isOn: $previews.outlookMail)
                Toggle("Recent pages on Linear, Notion, and Figma", isOn: $previews.recentPages)
                HStack {
                    Spacer()
                    Button("Done") { showsPreviews = false }.keyboardShortcut(.defaultAction)
                }
            }
            .toggleStyle(.checkbox)
            .padding(24)
        }
    }

}

enum QuitWarning {
    static let key = "shouldWarnBeforeQuitting"
    static let isOnByDefault = true

    static var isOn: Bool {
        get { UserDefaults.standard.object(forKey: key) as? Bool ?? isOnByDefault }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }
}

import ODK
import OdyApplication
import SwiftUI

struct ProfilePreferencePane: View {
    let engine: any BrowserApplication
    let spaces: any SpaceRecords
    @Bindable var state: PreferencesState
    let openSettings: (ChromiumSettings, UUID) -> Void
    let openHelp: (URL) -> Void
    let create: () -> Void
    let delete: (ProfileState) -> Void
    let rename: (ProfileState) -> Void
    let askAboutArchive: (AutoArchiveInactiveThreshold, UUID) -> Void

    private static let blurb: LocalizedStringKey =
        """
        Profiles help keep your data separate across Spaces — like history, logins, cookies, and extensions. You can \
        use any Profile across one or more Spaces. \
        [Learn more.](https://resources.arc.net/hc/en-us/articles/19227964556183-Profiles-Separate-Work-Personal-Browsing)
        """

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(Self.blurb)
                    .environment(
                        \.openURL,
                        OpenURLAction {
                            openHelp($0); return .handled
                        })
                HStack(alignment: .top, spacing: 10) {
                    ProfileList(profiles: state.profiles, spaceCount: spaceCount, selection: $state.currentProfileID) {
                        EditProfilesFooterView(
                            selectedProfile: state.currentProfile?.id,
                            inUse: state.currentProfile.map { spaceCount($0.id) > 0 } ?? true,
                            add: create, delete: { state.currentProfile.map(delete) },
                            edit: { state.currentProfile.map(rename) })
                    }
                    .frame(width: 205)
                    if let profile = state.currentProfile { contents(of: profile.id).frame(width: 341) }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 64)
            .padding(.vertical, 20)
        }
    }

    private func spaceCount(_ profileID: UUID) -> Int {
        spaces.spaces.count { $0.profile.rawValue == profileID }
    }

    private func contents(of profile: UUID) -> some View {
        let preferences = engine.browserContext(id: profile).preferences
        return VStack(alignment: .leading, spacing: 8) {
            SearchSettingsSection(preferences: preferences) { openSettings(.searchEngines, profile) }
            PreferencesPaneSection {
                AutoArchiveView(
                    profileID: profile, profiles: state.profiles.map(\.id), openHelp: openHelp,
                    ask: { askAboutArchive($0, profile) }
                )
                .id(profile)
                PreferenceRowDivider()
                DownloadLocationView(preferences: preferences)
            }
            DataActionButtonsView { openSettings($0, profile) }
        }
    }
}

private struct DataActionButtonsView: View {
    let open: (ChromiumSettings) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Your Data and Settings").font(.system(size: 11)).foregroundStyle(.secondary).padding(.leading, 10)
            VStack(spacing: 0) {
                button("lock.fill", PaneColor.blue, "Privacy and Security", .privacy)
                button("key.fill", PaneColor.green, "Passwords", .passwords)
                button("creditcard.and.123", PaneColor.yellow, "Credit Cards", .creditCards)
                button("bell.fill", PaneColor.orange, "Notifications", .notifications)
                button("trash.fill", PaneColor.red, "Clear Browsing Data", .privacy)
            }
            .padding(.vertical, 5)
            .background(PreferencesPaneSectionBackground())
        }
        .padding(.top, 4)
    }

    private func button(_ icon: String, _ color: Color, _ label: String, _ page: ChromiumSettings) -> some View {
        Button {
            open(page)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 12))
                    .foregroundStyle(.white)
                    .frame(width: 24, height: 24)
                    .background(color, in: RoundedRectangle(cornerRadius: 6))
                Text(label)
                Spacer(minLength: 0)
                Image(systemName: "arrow.right")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(PaneColor.arrow)
            }
            .padding(.horizontal, 10)
            .frame(height: 34)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

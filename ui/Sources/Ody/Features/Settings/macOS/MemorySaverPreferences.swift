import OdyApplication
import OdyIdentity
import SwiftUI

struct MemorySaverPreferences: View {
    let sites: KeptSites
    let profiles: [ProfileState]
    let used: () -> Void
    @AppStorage(OptimizerSettings.enabledKey) private var isOn = OptimizerSettings.isEnabledByDefault
    @State private var chosen: UUID?
    @State private var typed = ""
    @State private var wasRefused = false
    @State private var showsInfo = false

    private var profile: ProfileState? { profiles.first { $0.id == chosen } ?? profiles.first }

    var body: some View {
        Text("Performance").font(.system(size: 11)).foregroundStyle(.secondary).padding(.leading, 10)
            .padding(.top, 4)
        PreferencesPaneSection {
            PreferenceRow(height: 36) {
                HStack(spacing: 4) {
                    Text("Memory Saver")
                    Button {
                        showsInfo.toggle()
                    } label: {
                        Image(systemName: "info.circle")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("About Memory Saver")
                    .popover(isPresented: $showsInfo) {
                        Text(
                            """
                            Ody pauses inactive tabs and may unload them to free up memory. Unloaded tabs reload \
                            when you return. Tabs playing audio or on a call stay active. Ody won’t unload a tab \
                            if it detects unsaved changes.
                            """
                        )
                        .frame(width: 300, alignment: .leading)
                        .padding()
                    }
                }
            } control: {
                Toggle(
                    "Memory Saver",
                    isOn: Binding {
                        isOn
                    } set: {
                        isOn = $0
                        used()
                    }
                )
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
            }
            if let profile {
                PreferenceRowDivider()
                KeptSitesList(
                    sites: sites, profile: profile, profiles: profiles, used: used, chosen: $chosen, typed: $typed,
                    wasRefused: $wasRefused
                )
                .disabled(!isOn)
                .opacity(isOn ? 1 : 0.4)
            }
        }
        VStack(alignment: .leading, spacing: 4) {
            Text(
                profiles.count > 1
                    ? "Memory Saver applies to all profiles. This list applies only to the selected profile."
                    : "Memory Saver won’t pause or unload tabs from these sites.")
            if wasRefused { Text("Enter a site’s address, like example.com.") }
            if let error = sites.error { Text(error) }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 10)
    }
}

private struct KeptSitesList: View {
    let sites: KeptSites
    let profile: ProfileState
    let profiles: [ProfileState]
    let used: () -> Void
    @Binding var chosen: UUID?
    @Binding var typed: String
    @Binding var wasRefused: Bool
    @FocusState private var isEditing: Bool

    var body: some View {
        PreferenceRow {
            Text("Keep these sites active")
        } control: {
            if profiles.count > 1 {
                Picker(
                    "Profile",
                    selection: Binding {
                        profile.id
                    } set: {
                        chosen = $0
                    }
                ) {
                    ForEach(profiles) { Text($0.name).tag($0.id) }
                }
                .preferencePopup()
            }
        }
        ForEach(sites.sites(of: ProfileID(profile.id)), id: \.self) { site in
            PreferenceRowDivider()
            PreferenceRow(height: 32) {
                Text(site).lineLimit(1).truncationMode(.middle)
            } control: {
                Button {
                    sites.remove(site, from: ProfileID(profile.id))
                    used()
                } label: {
                    Image(systemName: "minus.circle")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .accessibilityLabel("Remove \(site)")
                .odyToolTip("Remove \(site)")
            }
        }
        PreferenceRowDivider()
        PreferenceRow {
            TextField("example.com", text: $typed)
                .textFieldStyle(.roundedBorder)
                .accessibilityLabel("Site to keep active in \(profile.name)")
                .focused($isEditing)
                .onSubmit(add)
                .onExitCommand { isEditing = false }
                .onChange(of: typed) { wasRefused = false }
                .padding(.trailing, 8)
        } control: {
            Button("Add Site", action: add)
                .disabled(typed.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }

    private func add() {
        guard !typed.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        wasRefused = !sites.add(typed, to: ProfileID(profile.id))
        if !wasRefused {
            typed = ""
            used()
        }
    }
}

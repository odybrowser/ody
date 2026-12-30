import OdyAdBlocker
import SwiftUI

struct AdBlockPreferences: View {
    let adBlocker: AdBlocker
    let openInfo: (URL) -> Void
    let used: () -> Void
    @State private var showsAdvanced = false

    var body: some View {
        PreferencesPaneSection {
            PreferenceRow {
                Text("Ad Blocker").bold()
            } control: {
                Button(adBlocker.isEnabled ? "Turn Off All" : "Turn On") {
                    adBlocker.setEnabled(!adBlocker.isEnabled)
                    used()
                }
            }
            PreferenceRowDivider()
            VStack(spacing: 0) {
                PreferenceToggle(title: "Block Ads", isOn: binding(.ads))
                PreferenceRowDivider()
                PreferenceToggle(title: "Block Trackers", isOn: binding(.trackers))
                PreferenceRowDivider()
                PreferenceToggle(isOn: binding(.cookieBanners)) {
                    HStack(spacing: 4) {
                        Text("Block Cookie Banners")
                        Image(systemName: "info.circle")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .odyToolTip("Blocking cookie banners may cause pages to load incorrectly.")
                    }
                }
                PreferenceRowDivider()
                PreferenceRow {
                    Text("Advanced Settings")
                } control: {
                    Button("Ad Block Settings…") { showsAdvanced = true }
                }
            }
            .disabled(!adBlocker.isEnabled)
            .opacity(adBlocker.isEnabled ? 1 : 0.4)
        }
        .sheet(isPresented: $showsAdvanced) {
            AdBlockSettingsDialog(adBlocker: adBlocker, openInfo: openInfo, used: used)
        }
        VStack(alignment: .leading, spacing: 4) {
            Text("Applies to all profiles.")
            if adBlocker.isDownloading {
                Text("Downloading filters…")
            } else if adBlocker.isApplying {
                ProgressView().controlSize(.small)
            }
            if let error = adBlocker.error { Text(error) }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 10)
    }

    private func binding(_ toggle: BlockListToggle) -> Binding<Bool> {
        Binding {
            adBlocker.isOn(toggle)
        } set: {
            adBlocker.set(toggle, on: $0)
            used()
        }
    }
}

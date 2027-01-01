import ODK
import OdyAdBlocker
import OdyApplication
import SwiftUI

struct SiteSettingsSection: View {
    let settings: SiteSettingsController
    let developer: DeveloperController
    let chrome: any PageChrome
    let dismiss: () -> Void
    @State private var changed: [SiteSetting] = []
    @State private var hovering = false
    @AppStorage(OptimizerSettings.enabledKey) private var memorySaverIsOn = OptimizerSettings.isEnabledByDefault

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                dismiss()
                settings.showDetails()
            } label: {
                HStack {
                    Text("Settings")
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Text("More")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.tertiary)
                        .opacity(hovering ? 1 : 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            ForEach(changed.filter { $0.type != .automaticPictureInPicture }, id: \.type) { setting in
                SiteSettingRow(setting: setting) { toggle(setting) }
            }
            if let page = chrome.frontPage, let url = page.url, ["http", "https"].contains(url.scheme ?? ""),
                url.host() != nil, let blocker = settings.adBlocker
            {
                let on = blocker.isEnabled && !blocker.isExcluded(url)
                SiteSettingRow(title: "Block Ads & Trackers", value: on ? "On" : "Off", symbol: "shield.fill", isOn: on)
                {
                    dismiss()
                    settings.toggleBlocking(on: page)
                }
                .disabled(!blocker.isEnabled)
                .odyToolTip(
                    !blocker.isEnabled
                        ? "The built-in ad blocker is off. You can change this in Settings."
                        : on
                            ? "The built-in ad blocker is turned on for this site."
                            : "The built-in ad blocker is disabled for this site.")
            }
            if let kept = settings.keptSite {
                let on = memorySaverIsOn && !kept.isKept
                SiteSettingRow(title: "Memory Saver", value: on ? "On" : "Off", symbol: "bolt.fill", isOn: on) {
                    kept.toggle()
                    settings.noted(.feature(.memorySaver))
                }
                .disabled(!memorySaverIsOn || kept.isSetByProfile)
                .odyToolTip(kept.explanation(memorySaverIsOn: memorySaverIsOn))
            }
            if let site = RecentPagesSite(url: chrome.frontPage?.url), let previews = settings.previews() {
                let on = previews.isEnabled(site)
                SiteSettingRow(title: "\(site.name) Previews", value: on ? "On" : "Off", symbol: "eye.fill", isOn: on) {
                    previews.setEnabled(!on, for: site)
                }
                .disabled(!previews.recentPages)
            }
            if GoogleCalendarAPI.matches(chrome.frontPage?.url), let previews = settings.previews() {
                let on = previews.calendarEnabled
                SiteSettingRow(
                    title: "Google Calendar Previews", value: on ? "On" : "Off", symbol: "eye.fill", isOn: on
                ) {
                    previews.calendarSiteEnabled.toggle()
                }
                .disabled(!previews.googleCalendar)
            }
            if GmailAccount(url: chrome.frontPage?.url) != nil, let previews = settings.previews() {
                let on = previews.gmailEnabled
                SiteSettingRow(title: "Gmail Previews", value: on ? "On" : "Off", symbol: "eye.fill", isOn: on) {
                    previews.gmailSiteEnabled.toggle()
                }
                .disabled(!previews.gmail)
            }
            if let host = developer.host, host.developerModeAddress != nil {
                let on = host.isDeveloperModeOn
                SiteSettingRow(title: "Developer Mode", value: on ? "On" : "Off", symbol: "hammer.fill", isOn: on) {
                    dismiss()
                    developer.perform(.toggleDeveloperMode)
                }
            }
            if let setting = changed.first(where: { $0.type == .automaticPictureInPicture }) {
                SiteSettingRow(setting: setting) { toggle(setting) }
            }
        }
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onAppear { changed = settings.settings }
    }

    private func toggle(_ setting: SiteSetting) {
        settings.toggle(setting)
        changed = settings.settings
    }
}

struct SiteSettingRow: View {
    let title: String
    let value: String
    let symbol: String
    let isOn: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 9) {
                SiteControlsBadge(
                    symbol: symbol, font: .system(size: 12, weight: .semibold), size: 28, opacity: isOn ? 1 : 0.33)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.system(size: 13, weight: .semibold))
                    Text(value)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)
                Spacer(minLength: 0)
            }
            .frame(height: 33)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

extension SiteSettingRow {
    init(setting: SiteSetting, toggle: @escaping () -> Void) {
        let isOn = setting.value.isAllowed
        self.init(
            title: setting.type.title, value: isOn ? "Allowed" : "Blocked", symbol: "gearshape.fill", isOn: isOn,
            toggle: toggle)
    }
}

extension SiteSettingValue {
    var isAllowed: Bool { self == .allow || self == .sessionOnly }
}

extension SiteSettingType {
    var title: String {
        switch self {
        case .geolocation, .geolocationWithOptions: "Location"
        case .camera: "Camera"
        case .cameraPanTiltZoom: "Camera Use & Movement"
        case .microphone: "Microphone"
        case .sensors: "Motion Sensors"
        case .notifications: "Notifications"
        case .javascript: "JavaScript"
        case .images: "Images"
        case .popups: "Pop-Ups and Redirects"
        case .windowManagement: "Window Management"
        case .ads: "Intrusive Ads"
        case .backgroundSync: "Background Sync"
        case .sound: "Sound"
        case .automaticDownloads: "Automatic Downloads"
        case .midiSysex: "MIDI Device Control"
        case .clipboardReadWrite: "Clipboard"
        case .usbGuard: "USB Devices"
        case .hidGuard: "HID Devices"
        case .serialGuard: "Serial Ports"
        case .fileSystemWriteGuard: "File Editing"
        case .localFonts: "Fonts"
        case .bluetoothGuard: "Bluetooth Devices"
        case .bluetoothScanning: "Bluetooth Scanning"
        case .handTracking: "Hand Tracking"
        case .vr: "Virtual Reality"
        case .ar: "Augmented Reality"
        case .idleDetection: "Your Device Use"
        case .federatedIdentityAPI: "Third-Party Sign-In"
        case .automaticPictureInPicture: "Automatic Picture-In-Picture"
        case .capturedSurfaceControl: "Scrolling and Zooming Shared Tabs"
        case .automaticFullscreen: "Automatic Full Screen"
        case .keyboardLock: "Keyboard Override"
        case .pointerLock: "Mouse Lock and Use"
        case .webAppInstallation: "Web App Installations"
        case .localNetwork: "Local Network"
        case .loopbackNetwork: "Apps on Device"
        }
    }
}

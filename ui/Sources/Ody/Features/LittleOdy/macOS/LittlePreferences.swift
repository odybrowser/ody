import Foundation
import OdyApplication

enum LittleBrowserPreferences {
    static let globalHotkeyKey = "globalLittleBrowserHotkeyEnabled"
    static let optionCommandClickKey = "optionCommandClickLittleArcEntryPointEnabled"
    static let externalLinksKey = "openExternalLinksInLittleBrowserEnabled"
    static let autoArchiveThresholdKey = "autoArchiveLittleArcTimeThreshold"
    static let domainToProfileKey = "domainToProfilePreferences"
    static let tipCountKey = "littleBrowserNUXPresentationCount"
    static let bypassProfileDialogKey = "shouldBypassConfirmLittleBrowserProfileDialog"
    static let shortcutID = "showLittleArc"

    static func register() {
        UserDefaults.standard.register(
            defaults: [globalHotkeyKey: true, optionCommandClickKey: true, externalLinksKey: true])
    }

    static var opensOnOptionCommandClick: Bool { UserDefaults.standard.bool(forKey: optionCommandClickKey) }
    static var opensExternalLinks: Bool { UserDefaults.standard.bool(forKey: externalLinksKey) }

    static var autoArchiveThreshold: AutoArchiveLittleArcThreshold {
        UserDefaults.standard.string(forKey: autoArchiveThresholdKey).flatMap(AutoArchiveLittleArcThreshold.init)
            ?? .sixHours
    }

    static func preferredProfile(for url: URL) -> UUID? {
        guard let host = url.host(),
            let stored = UserDefaults.standard.dictionary(forKey: domainToProfileKey)?[host] as? String
        else { return nil }
        return UUID(uuidString: stored)
    }

    static func setPreferredProfile(_ profileID: UUID, for url: URL) {
        guard let host = url.host() else { return }
        var stored = UserDefaults.standard.dictionary(forKey: domainToProfileKey) ?? [:]
        stored[host] = profileID.uuidString
        UserDefaults.standard.set(stored, forKey: domainToProfileKey)
    }
}

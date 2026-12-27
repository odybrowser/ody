import Foundation

package enum LittleBrowserPreferences {
    package static let globalHotkeyKey = "globalLittleBrowserHotkeyEnabled"
    package static let optionCommandClickKey = "optionCommandClickLittleArcEntryPointEnabled"
    package static let externalLinksKey = "openExternalLinksInLittleBrowserEnabled"
    package static let autoArchiveThresholdKey = "autoArchiveLittleArcTimeThreshold"
    package static let domainToProfileKey = "domainToProfilePreferences"
    package static let tipCountKey = "littleBrowserNUXPresentationCount"
    package static let bypassProfileDialogKey = "shouldBypassConfirmLittleBrowserProfileDialog"
    package static let shortcutID = "showLittleArc"

    package static func register() {
        UserDefaults.standard.register(
            defaults: [globalHotkeyKey: true, optionCommandClickKey: true, externalLinksKey: true])
    }

    package static var opensOnOptionCommandClick: Bool { UserDefaults.standard.bool(forKey: optionCommandClickKey) }
    package static var opensExternalLinks: Bool { UserDefaults.standard.bool(forKey: externalLinksKey) }

    package static var autoArchiveThreshold: AutoArchiveLittleArcThreshold {
        UserDefaults.standard.string(forKey: autoArchiveThresholdKey).flatMap(AutoArchiveLittleArcThreshold.init)
            ?? .sixHours
    }

    package static func preferredProfile(for url: URL) -> UUID? {
        guard let host = url.host(),
            let stored = UserDefaults.standard.dictionary(forKey: domainToProfileKey)?[host] as? String
        else { return nil }
        return UUID(uuidString: stored)
    }

    package static func setPreferredProfile(_ profileID: UUID, for url: URL) {
        guard let host = url.host() else { return }
        var stored = UserDefaults.standard.dictionary(forKey: domainToProfileKey) ?? [:]
        stored[host] = profileID.uuidString
        UserDefaults.standard.set(stored, forKey: domainToProfileKey)
    }
}

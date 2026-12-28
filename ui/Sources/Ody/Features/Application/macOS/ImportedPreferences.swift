import Foundation
import OdyApplication
import OdyIdentity
import OdyPersistence

enum ImportedPreferences {
    private struct Chrome: Decodable {
        let sidebarMode: SidebarMode?
        let sidebarWidth: Double?
    }

    static func claim(_ imported: Date) -> Bool {
        let key = "appliedLegacyImport"
        let stamp = imported.timeIntervalSinceReferenceDate
        guard UserDefaults.standard.object(forKey: key) as? Double != stamp else { return false }
        UserDefaults.standard.set(stamp, forKey: key)
        return true
    }

    static func seed(from attributes: [LegacyAttribute]) {
        var imported: [String: SpaceID] = [:]
        var latest: String?
        for attribute in attributes {
            switch attribute.name {
            case "importedFrom": imported[attribute.value] = SpaceID(attribute.source)
            case "dismissedFavoritesHint": FavoritesHintPreferences.dismiss(for: ProfileID(attribute.source))
            case "windowRecord": seedChrome(of: WindowID(attribute.source), from: attribute.value)
            case "sidebarPreferences": latest = attribute.value
            default: break
            }
        }
        if let latest { seedChrome(of: nil, from: latest) }
        if !imported.isEmpty { ImportedSpacesPreferences.add(imported) }
    }

    private static func seedChrome(of window: WindowID?, from record: String) {
        guard let chrome = try? JSONDecoder().decode(Chrome.self, from: Data(record.utf8)) else { return }
        var value = SidebarViewPreferences()
        if let mode = chrome.sidebarMode { value.sidebarMode = mode }
        if let width = chrome.sidebarWidth { value.sidebarWidth = width }
        SidebarChromePreferences.write(value, for: window)
    }
}

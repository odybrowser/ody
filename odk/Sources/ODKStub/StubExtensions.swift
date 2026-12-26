import AppKit
import Foundation
import ODK
import Observation
import SwiftUI

@MainActor
@Observable
final class StubExtensions: Extensions {
    struct Entry {
        let item: BrowserExtension
        let permissions: [String]
    }

    static let catalog: [Entry] = [
        ("tabtidy", "Tab Tidy", ["Read and change all your data on all websites"]),
        ("darknotes", "Dark Notes", []),
        ("wordcount", "Word Count", ["Read your browsing history", "Display notifications"]),
        ("linkgrab", "Link Grab", ["Read and change all your data on all websites"]),
        ("colorpick", "Color Pick", []),
        ("jsonview", "JSON View", ["Read and change your data on a number of websites"]),
    ].map { Entry(item: BrowserExtension(id: $0.0, name: $0.1, version: "1.0"), permissions: $0.2) }

    private(set) var items = [StubExtensions.catalog[0].item]
    private(set) var pinned = [StubExtensions.catalog[0].item.id]

    private let formatterPreference: String
    private static let formatter = BrowserExtension(
        id: BrowserExtension.jsonFormatterID, name: "JSON Formatter", version: "0.10.2")

    init(profileID: UUID) {
        formatterPreference = "stubJSONFormatter.\(profileID.uuidString)"
        let state = UserDefaults.standard.string(forKey: formatterPreference)
        if state == "enabled" || state == "disabled" {
            var formatter = Self.formatter
            formatter.isEnabled = state == "enabled"
            install(formatter)
        }
    }

    func installJSONFormatterIfNeeded() {
        guard UserDefaults.standard.object(forKey: formatterPreference) == nil else { return }
        install(Self.formatter)
        UserDefaults.standard.set("enabled", forKey: formatterPreference)
    }

    var nextToInstall: Entry? {
        Self.catalog.first { entry in !items.contains { $0.id == entry.item.id } }
    }

    func setEnabled(_ enabled: Bool, id: BrowserExtension.ID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].isEnabled = enabled
        if id == Self.formatter.id {
            UserDefaults.standard.set(enabled ? "enabled" : "disabled", forKey: formatterPreference)
        }
    }

    func uninstall(_ id: BrowserExtension.ID) {
        if id == Self.formatter.id { UserDefaults.standard.set("removed", forKey: formatterPreference) }
        items.removeAll { $0.id == id }
        pinned.removeAll { $0 == id }
    }

    func install(_ item: BrowserExtension) {
        guard !items.contains(where: { $0.id == item.id }) else { return }
        items = (items + [item]).sorted { $0.name < $1.name }
        pinned.append(item.id)
    }

    func setPinned(_ isPinned: Bool, id: BrowserExtension.ID) {
        pinned.removeAll { $0 == id }
        if isPinned { pinned.append(id) }
    }

    static func icon(for id: String) -> NSImage? {
        URL(string: "https://\(id).stub").flatMap(StubPage.icon(for:))
    }
}

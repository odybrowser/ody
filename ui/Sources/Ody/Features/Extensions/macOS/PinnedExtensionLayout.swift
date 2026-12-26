import Foundation
import ODK

enum PinnedExtensionLayout {
    static func fitsInAddressField(count: Int, sidebarWidth: CGFloat) -> Bool {
        guard count > 0 else { return true }
        return CGFloat(count) * 28 + CGFloat(max(0, count - 1)) + 136 <= sidebarWidth
    }

    static func addressFieldActions(
        _ pinned: [ExtensionAction], sidebarWidth: CGFloat, hasFavorites: Bool, staticButtons: Int
    ) -> [ExtensionAction] {
        guard !pinned.isEmpty else { return [] }
        if hasFavorites {
            return fitsInAddressField(count: pinned.count, sidebarWidth: sidebarWidth) ? pinned : []
        }
        let room = sidebarWidth - 100 - CGFloat(staticButtons) * 28
        let cap = max(1, Int(floor(room / 28)))
        return Array(pinned.suffix(cap))
    }

    static func trayActions(
        _ pinned: [ExtensionAction], sidebarWidth: CGFloat, hasFavorites: Bool
    ) -> [ExtensionAction] {
        guard hasFavorites, !pinned.isEmpty, !fitsInAddressField(count: pinned.count, sidebarWidth: sidebarWidth) else {
            return []
        }
        return pinned
    }
}

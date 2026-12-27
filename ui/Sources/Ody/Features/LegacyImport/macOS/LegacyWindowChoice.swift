import Foundation
import OdyDomain

struct LegacyWindowChoice {
    let primary: UUID
    let copies: [UUID]
    let isRecoverable: Bool
}

extension LegacyImportPlanner {
    var sharedWindows: [LegacyWindowRecord] {
        windows.filter { $0.style.sidebarContext == .global }.sorted { $0.id.uuidString < $1.id.uuidString }
    }

    func windowChoice(for item: LegacyItem, in space: LegacySpace) -> LegacyWindowChoice {
        let ids = Set([item.id] + state.tree.descendants(of: item.id).map(\.id))
        let shared = sharedWindows
        let holders = Set(
            sessions.keys.filter { ids.contains($0.itemId) && $0.browser.contextID == space.profileID }
                .map(\.browser.windowID))
        let selecting = shared.filter { $0.selectedTabID.map(ids.contains) == true }
        let recent = shared.compactMap { window in
            ids.compactMap { window.lastActiveDates[$0] }.max().map { (window, $0) }
        }
        .max { $0.1 < $1.1 }?.0
        let primary =
            shared.first { holders.contains($0.id) } ?? selecting.first ?? recent
            ?? shared.first { $0.selectedSpaceID == space.id } ?? shared.first
        guard let primary else {
            return LegacyWindowChoice(primary: DerivedIdentifier.recoverableWindow, copies: [], isRecoverable: true)
        }
        return LegacyWindowChoice(
            primary: primary.id, copies: selecting.map(\.id).filter { $0 != primary.id }, isRecoverable: false)
    }
}

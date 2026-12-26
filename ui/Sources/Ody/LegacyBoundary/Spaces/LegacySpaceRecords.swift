import Foundation
import OdyApplication
import OdyDomain

@MainActor
final class LegacySpaceRecords: SpaceRecords {
    private let store: SidebarStore

    init(store: SidebarStore) {
        self.store = store
    }

    var spaces: [SpaceEntry] { store.state.spaces.map { SpaceEntry($0, isShared: true) } }

    func space(_ id: SpaceID) -> SpaceEntry? {
        store.state.space(id.rawValue).map { SpaceEntry($0, isShared: store.state.isGlobal($0.id)) }
    }

    func holds(_ profile: ProfileID) -> Bool { store.state.profile(profile.rawValue) != nil }

    func add(name: String, profile: ProfileID, icon: String?, theme: WindowTheme?, after: SpaceID?) -> SpaceID? {
        var created: SidebarSpace?
        store.edit {
            created = $0.addSpace(
                name: name, profileID: profile.rawValue, icon: icon, theme: theme, after: after?.rawValue)
        }
        return created.map { SpaceID($0.id) }
    }

    func rename(_ space: SpaceID, to name: String) { store.edit { $0.renameSpace(space.rawValue, to: name) } }

    func setIcon(_ icon: String?, for space: SpaceID) { store.edit { $0.setSpaceIcon(icon, for: space.rawValue) } }

    func setTheme(_ theme: WindowTheme?, for space: SpaceID) {
        store.edit { $0.setSpaceTheme(theme, for: space.rawValue) }
    }

    func move(_ space: SpaceID, to index: Int) { store.edit { $0.moveSpace(space.rawValue, to: index) } }
}

extension SpaceEntry {
    init(_ space: SidebarSpace, isShared: Bool) {
        self.init(
            id: SpaceID(space.id), name: space.name, icon: space.icon, profile: ProfileID(space.profileID),
            theme: space.customInfo?.windowTheme, isShared: isShared)
    }
}

import OdyDomain
import OdyIdentity

@MainActor
package final class StoreSpaceRecords: SpaceRecords {
    private let stores: ContextStores
    package var refused: (EditRejection) -> Void = { _ in }

    package init(stores: ContextStores) {
        self.stores = stores
    }

    package var spaces: [SpaceEntry] {
        stores.directory.references.compactMap { entry($0.space, in: $0.context) }
    }

    package func space(_ id: SpaceID) -> SpaceEntry? {
        stores.store(owning: id).flatMap { entry(id, in: $0.context) }
    }

    package func holds(_ profile: ProfileID) -> Bool {
        stores.store(ContextID(profile: profile, mode: .regular)) != nil
    }

    package func add(
        name: String, profile: ProfileID, icon: String?, theme: WindowTheme?, after: SpaceID?
    ) -> SpaceID? {
        let space = Space(id: .fresh(), name: name, icon: icon, theme: theme)
        let index = after.flatMap { id in stores.directory.references.firstIndex { $0.space == id } }.map { $0 + 1 }
        do {
            try stores.addSpace(space, in: ContextID(profile: profile, mode: .regular), at: index)
            return space.id
        } catch {
            refused(error)
            return nil
        }
    }

    package func rename(_ space: SpaceID, to name: String) { commit(.renameSpace(space, to: name), to: space) }

    package func setIcon(_ icon: String?, for space: SpaceID) { commit(.setSpaceIcon(space, to: icon), to: space) }

    package func setTheme(_ theme: WindowTheme?, for space: SpaceID) {
        commit(.setSpaceTheme(space, to: theme), to: space)
    }

    package func move(_ space: SpaceID, to index: Int) { stores.moveSpace(space, to: index) }

    private func commit(_ edit: TabEdit, to space: SpaceID) {
        guard let store = stores.store(owning: space) else { return }
        do {
            try store.commit(edit)
        } catch {
            refused(error)
        }
    }

    private func entry(_ id: SpaceID, in context: ContextID) -> SpaceEntry? {
        stores.store(context)?.records.spaces[id].map {
            SpaceEntry(
                id: id, name: $0.name, icon: $0.icon, profile: context.profile, theme: $0.theme,
                isShared: $0.isShared)
        }
    }
}

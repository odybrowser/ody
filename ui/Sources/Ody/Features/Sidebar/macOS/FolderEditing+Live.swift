import AppKit
import OdyApplication
import OdyDomain
import OdyIdentity
import OdyLiveFolders

extension FolderEditing {
    func live(_ management: FolderManagement, in space: SpaceID) -> FolderID? {
        guard let store = records.store(owning: space) else { return nil }
        return store.records.descendants(of: .container(.pinned(space))).compactMap(\.folder).first {
            store.folder($0)?.management == management
        }
    }

    func toggleLive(_ management: FolderManagement, in space: SpaceID) {
        guard management != .feed, let folder = live(management, in: space) else {
            return createLive(management, in: space)
        }
        confirmDeletion(of: [folder])
    }

    func createLive(_ management: FolderManagement, in space: SpaceID) {
        guard records.kind == .regular, records.store(owning: space)?.space(space)?.isShared == true else { return }
        guard management == .feed else { return insertLive(management, in: space) }
        guard let window = window() else { return }
        FeedAddressPrompt.present(on: window) { [weak self] address in
            self?.insertLive(.feed, in: space, choices: ManagedFolderChoices(feedAddress: address))
        }
    }

    func editFeed(of folder: FolderID) {
        guard let window = window(),
            let address = records.store(holding: ItemID.folder(folder))?.folder(folder)?.choices?.feedAddress
        else { return }
        FeedAddressPrompt.present(on: window, replacing: address) { [weak self] in self?.setFeed(folder, $0) }
    }

    private func insertLive(_ management: FolderManagement, in space: SpaceID, choices: ManagedFolderChoices? = nil) {
        guard let store = records.store(owning: space) else { return }
        leaveLibrary()
        if space != selection.shownSpace { switching.selectSpace(space) }
        let source = management.source
        let folder = Folder(
            id: FolderID(UUID()), title: choices?.feedAddress.map(FeedAddress.title(of:)) ?? source.title,
            icon: source.icon, management: management, choices: choices)
        guard (try? store.commit(.insertFolder(folder, into: .container(.pinned(space)), at: nil))) != nil else {
            return
        }
        created(folder.id, startEditing: false)
        state.revealManaged(folder.id, for: .seconds(LiveFolderReveal.duration))
        refresh(folder.id, true)
    }
}

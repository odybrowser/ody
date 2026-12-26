import AppKit
import OdyApplication

@MainActor
final class LegacyImportHost: ImportHost {
    private weak var store: SidebarStore?
    private var staged: SidebarState?

    init(store: SidebarStore) { self.store = store }

    var canWrite: Bool { store?.canImport ?? false }
    var isQuitting: Bool { store?.quitting ?? true }
    var sidebarProfiles: [UUID] { store?.state.profiles.map(\.id) ?? [] }
    var importedSpaces: Set<String> { Set(store?.state.spaces.compactMap(\.importedFrom) ?? []) }

    func space(of profile: UUID, preferring current: UUID?) -> UUID? {
        let spaces = store?.state.spaces.filter { $0.profileID == profile } ?? []
        return (spaces.first { $0.id == current } ?? spaces.first)?.id
    }

    func stage(_ placement: ImportPlacement) throws -> UUID {
        guard let store else { throw ImportError.save }
        var state = store.state
        for profile in placement.profiles {
            let destination = state.profile(profile.destination) ?? state.addProfile(profile.destination)
            for node in profile.favorites { node.append(to: destination.favoritesRootID, in: &state.tree) }
        }
        let firstIndex = state.spaces.count
        for source in placement.spaces {
            if state.profile(source.profile) == nil { _ = state.addProfile(source.profile) }
            let space = state.addSpace(
                name: source.name ?? "Space \(state.spaces.count + 1)", profileID: source.profile, icon: source.icon,
                theme: source.theme, importedFrom: source.source)
            if let root = space.pinnedRootID { for node in source.pinned { node.append(to: root, in: &state.tree) } }
            for node in source.unpinned { node.append(to: space.unpinnedRootID, in: &state.tree) }
        }
        guard state.spaces.indices.contains(firstIndex) else { throw ImportError.destination }
        staged = state
        return state.spaces[firstIndex].id
    }

    func writeStaged() throws {
        guard let store, let staged else { throw ImportError.save }
        try store.writeImport(staged)
    }

    func adoptStaged() {
        guard let staged else { return }
        store?.edit { $0 = staged }
        self.staged = nil
    }

    func pin(_ nodes: [ImportedNode], titled title: String, in space: UUID, of profile: UUID) -> Bool {
        guard let store else { return false }
        let spaces = store.state.spaces.filter { $0.profileID == profile }
        guard let root = (spaces.first { $0.id == space } ?? spaces.first)?.pinnedRootID else { return false }
        store.edit { state in
            let folder = SidebarFolder(id: UUID(), title: title)
            state.tree.insert(SidebarItem(id: folder.id, kind: .folder(folder)), into: root, at: 0)
            for node in nodes { node.append(to: folder.id, in: &state.tree) }
        }
        return true
    }

    func setSavedIcon(_ icon: NSImage, for tab: UUID) { store?.setSavedFavicon(tab, icon) }
    func profileCreated(_ id: UUID) { store?.didCreateProfile(id) }
}

extension ImportedNode {
    fileprivate func append(to parent: UUID, in tree: inout SidebarTree) {
        tree.append(SidebarItem(id: id, kind: sidebarKind), to: parent)
        for child in children { child.append(to: id, in: &tree) }
    }

    private var sidebarKind: SidebarItem.Kind {
        switch kind {
        case .tab(let tab):
            .tab(
                SidebarTab(
                    id: id, title: tab.title, url: tab.url, customTitle: tab.customTitle, icon: tab.icon,
                    muteStatus: tab.isMuted.map { $0 ? .mute : .allowAudio }))
        case .folder(let title, let icon): .folder(SidebarFolder(id: id, title: title, icon: icon))
        case .split(let split):
            .splitView(
                {
                    var data = SidebarSplitViewData()
                    data.title = split.title
                    data.icon = split.icon
                    if split.isVertical { data.layoutOrientation = .vertical }
                    for (pane, width) in split.widths { data.itemWidthFactors[pane] = width }
                    return data
                }())
        }
    }
}

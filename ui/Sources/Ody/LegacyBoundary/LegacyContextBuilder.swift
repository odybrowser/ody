import Foundation
import OdyDomain

struct LegacyContextBuilder {
    let context: ContextID
    let source: LegacyContextConverter
    var spaces: [Space] = []
    var windows: Set<WindowID> = []
    var membership: [ParentID: [ItemID]] = [:]
    var folders: [Folder] = []
    var tabs: [Tab] = []
    var archive: [ArchiveRecord] = []
    var issues: [LegacyConversionIssue] = []

    private var profile: UUID { context.profile.rawValue }

    func records() throws(InvariantViolation) -> ContextRecords {
        try ContextRecords(
            context: context, spaces: spaces, windows: windows, membership: membership, folders: folders,
            tabs: tabs, archive: archive)
    }

    mutating func addShared(_ shared: [SidebarSpace]) {
        windows.formUnion(source.sharedWindows.map { WindowID($0.id) })
        let favorites = source.state.profile(profile).map { children(of: $0.favoritesRootID) } ?? []
        if shared.isEmpty, !favorites.isEmpty {
            issues.append(.unplacedFavorites(profile: profile, count: favorites.count))
        }
        for (index, space) in shared.enumerated() {
            let id = SpaceID(space.id)
            spaces.append(Space(id: id, name: space.name, icon: space.icon))
            membership[.container(.favorites(id))] = []
            membership[.container(.pinned(id))] = []
            for item in favorites {
                place(item, in: .container(.favorites(id)), copiedFor: index == 0 ? nil : space.id)
            }
            if index > 0, !favorites.isEmpty {
                issues.append(.favoritesCopied(profile: profile, space: space.id, count: favorites.count))
            }
            for item in children(of: space.pinnedRootID) { place(item, in: .container(.pinned(id)), folders: true) }
            for item in children(of: space.unpinnedRootID) { placeOrdinary(item, in: space) }
        }
    }

    mutating func addWindowSpace(_ space: SidebarSpace, window: UUID, surface: Space.Surface) {
        let id = SpaceID(space.id)
        windows.insert(WindowID(window))
        spaces.append(Space(id: id, name: space.name, icon: space.icon, scope: .window(WindowID(window), surface)))
        let parent = ParentID.container(.ordinary(id, WindowID(window)))
        membership[parent] = []
        for item in children(of: space.unpinnedRootID) { place(item, in: parent, window: window) }
    }

    mutating func addArchive(_ entry: SidebarArchivedTab) {
        guard source.state.tree.tab(entry.id) == nil else {
            issues.append(.archivedWhileOpen(entry.id))
            return
        }
        let origin: ArchiveRecord.Origin? =
            switch entry.source {
            case .space(let id): .space(SpaceID(id))
            case .standaloneSidebar: .standalone
            case .littleArc: .little
            case nil: nil
            }
        archive.append(
            ArchiveRecord(
                content: Content(id: ContentID(entry.id), address: entry.url, title: entry.title),
                title: entry.title, origin: origin, archivedAt: entry.archivedAt,
                reason: entry.reason == .auto ? .auto : .manual))
    }

    private mutating func placeOrdinary(_ item: SidebarItem, in space: SidebarSpace) {
        let choice = source.windowChoice(for: item, in: space)
        let id = SpaceID(space.id)
        if choice.isRecoverable, windows.insert(WindowID(choice.primary)).inserted {
            issues.append(.recoverableWindow(space: space.id))
        }
        place(item, in: .container(.ordinary(id, WindowID(choice.primary))), window: choice.primary)
        for window in choice.copies {
            issues.append(.ordinaryCopied(item.id, window: window))
            place(item, in: .container(.ordinary(id, WindowID(window))), copiedFor: window)
        }
    }

    private mutating func place(
        _ item: SidebarItem, in parent: ParentID, window: UUID? = nil, copiedFor scope: UUID? = nil,
        folders allowed: Bool = false, managed: Bool = false
    ) {
        guard let folder = item.folder else {
            guard var tab = source.tabs.tab(item, issues: &issues) else { return }
            if tab.liveLink != nil, !managed {
                tab.liveLink = nil
                issues.append(.liveLinkDropped(item.id))
            }
            if let scope {
                tab = tab.legacyCopy(for: scope)
            } else {
                for id in tab.contents.ids {
                    tab.contents[id: id]?.session = source.session(of: id.rawValue, profile: profile, window: window)
                }
            }
            tabs.append(tab)
            membership[parent, default: []].append(.tab(tab.id))
            return
        }
        guard allowed, scope == nil else {
            issues.append(.misplacedFolder(item.id))
            for child in children(of: item.id) { place(child, in: parent, window: window, copiedFor: scope) }
            return
        }
        let id = FolderID(item.id)
        self.folders.append(
            Folder(
                id: id, title: folder.title, icon: folder.icon,
                management: folder.gitHub == nil ? nil : .gitHubPullRequests))
        membership[parent, default: []].append(.folder(id))
        membership[.folder(id)] = []
        for child in children(of: item.id) {
            place(child, in: .folder(id), window: window, folders: true, managed: folder.gitHub != nil)
        }
    }

    private func children(of id: UUID?) -> [SidebarItem] {
        id.flatMap { source.state.tree[$0] }?.childIDs.compactMap { source.state.tree[$0] } ?? []
    }
}

extension Tab {
    func legacyCopy(for scope: UUID) -> Tab {
        func derived(_ id: ContentID) -> ContentID { ContentID(DerivedIdentifier.make(id.rawValue, scope: scope)) }
        var copy = Tab(
            id: TabID(DerivedIdentifier.make(id.rawValue, scope: scope)), contents: [], layout: layout,
            customTitle: customTitle, icon: icon, createdAt: createdAt, viewedAt: viewedAt, liveLink: liveLink)
        for content in contents {
            copy.contents.append(
                Content(
                    id: derived(content.id), address: content.address, title: content.title, mute: content.mute,
                    opener: content.opener, shownBeforeCreation: content.shownBeforeCreation))
        }
        copy.layout?.proportions = Dictionary(
            uniqueKeysWithValues: (layout?.proportions ?? [:]).map { (derived($0.key), $0.value) })
        return copy
    }
}

import Foundation
import OdyDomain
import OdyIdentity
import OdyPersistence

struct LegacyContextBuilder {
    let context: ContextID
    let source: LegacyImportPlanner
    var spaces: [Space] = []
    var windows: Set<WindowID> = []
    var membership: [ParentID: [ItemID]] = [:]
    var folders: [Folder] = []
    var tabs: [Tab] = []
    var archive: [ArchiveRecord] = []
    var issues: [LegacyImportIssue] = []
    var mappings: [LegacyMapping] = []
    var attributes: [LegacyAttribute] = []
    var unplaced: [LegacyUnplaced] = []
    var carriedSessions: [LegacySessionKey: UUID] = [:]

    var profile: UUID { context.profile.rawValue }

    func records() throws(InvariantViolation) -> ContextRecords {
        try ContextRecords(
            context: context, spaces: spaces, windows: windows, membership: membership, folders: folders,
            tabs: tabs, archive: archive)
    }

    mutating func addShared(_ shared: [LegacySpace]) {
        windows.formUnion(source.sharedWindows.map { WindowID($0.id) })
        let favorites = source.state.profile(profile).map { children(of: $0.favoritesRootID) } ?? []
        if shared.isEmpty, !favorites.isEmpty {
            issues.append(.unplacedFavorites(profile: profile, count: favorites.count))
            for item in favorites { keep(item, as: "favorite", reason: "noSpace") }
        }
        if let pending = source.state.profile(profile)?.pendingName {
            attributes.append(LegacyAttribute(source: profile, name: "pendingName", value: pending))
        }
        if source.state.profile(profile)?.dismissedFavoritesHint == true {
            attributes.append(LegacyAttribute(source: profile, name: "dismissedFavoritesHint", value: "true"))
        }
        for (index, space) in shared.enumerated() {
            let id = SpaceID(space.id)
            add(space, as: "space", scope: .shared)
            membership[.container(.favorites(id))] = []
            membership[.container(.pinned(id))] = []
            for item in favorites {
                place(item, in: .container(.favorites(id)), as: "favorite", copiedFor: index == 0 ? nil : space.id)
            }
            if index > 0, !favorites.isEmpty {
                issues.append(.favoritesCopied(profile: profile, space: space.id, count: favorites.count))
            }
            for item in children(of: space.pinnedRootID) {
                place(item, in: .container(.pinned(id)), as: "pinned", folders: true)
            }
            for item in children(of: space.unpinnedRootID) { placeOrdinary(item, in: space) }
        }
    }

    mutating func addWindowSpace(_ space: LegacySpace, window: UUID, surface: Space.Surface) {
        let id = SpaceID(space.id)
        windows.insert(WindowID(window))
        add(space, as: "windowSpace", scope: .window(WindowID(window), surface))
        let parent = ParentID.container(.ordinary(id, WindowID(window)))
        membership[parent] = []
        for item in children(of: space.unpinnedRootID) { place(item, in: parent, as: "windowTab", window: window) }
    }

    mutating func addArchive(_ entry: LegacyArchivedTab) {
        guard source.state.tree.tab(entry.id) == nil else {
            issues.append(.archivedWhileOpen(entry.id))
            map("archive", entry.id, to: "none", entry.id, "dropped")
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
                content: Content(id: ContentID(entry.id), address: entry.url, title: entry.title), origin: origin,
                archivedAt: entry.archivedAt, reason: entry.reason == .auto ? .auto : .manual))
        map("archive", entry.id, to: "archive", entry.id, "retained")
    }

    mutating func add(_ space: LegacySpace, as kind: String, scope: Space.Scope) {
        spaces.append(
            Space(
                id: SpaceID(space.id), name: space.name, icon: space.icon, theme: space.customInfo?.windowTheme,
                scope: scope))
        map(kind, space.id, to: "space", space.id, "retained")
        if let imported = space.importedFrom {
            attributes.append(LegacyAttribute(source: space.id, name: "importedFrom", value: imported))
        }
    }

    mutating func keep(_ item: LegacyItem, as kind: String, reason: String) {
        let items = [item] + source.state.tree.descendants(of: item.id)
        let payload = LegacySource.text(items.map(LegacySidebarFile.Item.init))
        unplaced.append(LegacyUnplaced(source: item.id, kind: kind, reason: reason, payload: payload ?? ""))
    }

    mutating func map(
        _ kind: String, _ source: UUID, to targetKind: String, _ target: UUID, _ disposition: String,
        scope: UUID? = nil
    ) {
        mappings.append(
            LegacyMapping(
                sourceKind: kind, source: source, scope: scope, targetKind: targetKind, target: target,
                profile: profile, disposition: disposition))
    }

    func children(of id: UUID?) -> [LegacyItem] {
        id.flatMap { source.state.tree[$0] }?.childIDs.compactMap { source.state.tree[$0] } ?? []
    }
}

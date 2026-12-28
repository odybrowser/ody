import Foundation
import IdentifiedCollections
import OdyDomain
import OdyIdentity

package enum ImportStep: Sendable {
    case addSpace(Space, ContextID)
    case edit([TabEdit], ContextID)
}

package struct ImportTranslation {
    package var window: WindowID
    package var sharedSpaces: [ProfileID: [SpaceID]]
    package var spaceCount: Int

    package init(window: WindowID, sharedSpaces: [ProfileID: [SpaceID]], spaceCount: Int) {
        self.window = window
        self.sharedSpaces = sharedSpaces
        self.spaceCount = spaceCount
    }

    package func steps(for placement: ImportPlacement) -> [ImportStep] {
        var steps: [ImportStep] = []
        var spaces = sharedSpaces
        var count = spaceCount
        for source in placement.spaces {
            count += 1
            let profile = ProfileID(source.profile)
            let context = ContextID(profile: profile, mode: .regular)
            let space = Space(
                id: SpaceID(UUID()), name: source.name ?? "Space \(count)", icon: source.icon, theme: source.theme)
            spaces[profile, default: []].append(space.id)
            steps.append(.addSpace(space, context))
            let edits =
                [.recognizeWindow(window)] + Self.edits(placing: source.pinned, in: .container(.pinned(space.id)))
                + Self.edits(
                    placing: source.unpinned.flatMap(Self.flattened), in: .container(.ordinary(space.id, window)))
            steps.append(.edit(edits, context))
        }
        for profile in placement.profiles where !profile.favorites.isEmpty {
            let id = ProfileID(profile.destination)
            var edits: [TabEdit] = []
            for (index, space) in (spaces[id] ?? []).enumerated() {
                let favorites = index == 0 ? profile.favorites : profile.favorites.map { $0.copied() }
                edits += Self.edits(placing: favorites.flatMap(Self.flattened), in: .container(.favorites(space)))
            }
            steps.append(.edit(edits, ContextID(profile: id, mode: .regular)))
        }
        return steps
    }

    package static func edits(placing nodes: [ImportedNode], in parent: ParentID) -> [TabEdit] {
        nodes.flatMap { node -> [TabEdit] in
            switch node.kind {
            case .folder(let title, let icon):
                let folder = Folder(id: FolderID(node.id), title: title, icon: icon)
                return [.insertFolder(folder, into: parent, at: nil)]
                    + edits(placing: node.children, in: .folder(folder.id))
            case .tab, .split:
                return tab(node).map { [.insertTab($0, into: parent, at: nil)] } ?? []
            }
        }
    }

    package static func tab(_ node: ImportedNode) -> Tab? {
        switch node.kind {
        case .tab(let tab):
            return Tab(
                id: TabID(node.id), contents: [content(tab, id: node.id)], customTitle: tab.customTitle, icon: tab.icon)
        case .split(let split):
            let panes = node.children.compactMap { pane in pane.tab.map { content($0, id: pane.id) } }
            guard panes.count > 1, panes.count <= Tab.contentLimit else { return nil }
            var proportions: [ContentID: Double] = [:]
            for pane in panes { proportions[pane.id] = split.widths[pane.id.rawValue] }
            if proportions.values.reduce(0, +) > 1.0001 { proportions = [:] }
            return Tab(
                id: TabID(node.id), contents: IdentifiedArray(uniqueElements: panes),
                layout: TabLayout(orientation: split.isVertical ? .vertical : .horizontal, proportions: proportions),
                customTitle: split.title, icon: split.icon)
        case .folder:
            return nil
        }
    }

    private static func content(_ tab: ImportedTab, id: UUID) -> Content {
        Content(
            id: ContentID(id), address: tab.url, title: tab.title,
            mute: tab.isMuted.map { $0 ? .muted : .audible })
    }

    private static func flattened(_ node: ImportedNode) -> [ImportedNode] {
        node.isFolder ? node.children.flatMap(flattened) : [node]
    }
}

extension ImportTranslation {
    @MainActor
    package init(window: WindowID, stores: ContextStores) {
        var shared: [ProfileID: [SpaceID]] = [:]
        for reference in stores.directory.references where !reference.context.isPrivate {
            shared[reference.context.profile, default: []].append(reference.space)
        }
        self.init(window: window, sharedSpaces: shared, spaceCount: stores.directory.references.count)
    }

    @MainActor
    package static func apply(_ steps: [ImportStep], to stores: ContextStores) throws(EditRejection) {
        for step in steps {
            switch step {
            case .addSpace(let space, let context): try stores.addSpace(space, in: context)
            case .edit(let edits, let context):
                guard let store = stores.store(context) else { throw EditRejection(.targetUnavailable, "\(context)") }
                _ = try store.commit(edits)
            }
        }
    }

    @MainActor
    package static func revert(_ steps: [ImportStep], in stores: ContextStores) {
        for step in steps.reversed() {
            switch step {
            case .addSpace(let space, _): _ = try? stores.removeSpace(space.id)
            case .edit(let edits, let context):
                guard let store = stores.store(context) else { continue }
                let placed = edits.compactMap { edit -> ItemID? in
                    switch edit {
                    case .insertTab(let tab, .container, _): .tab(tab.id)
                    case .insertFolder(let folder, .container, _): .folder(folder.id)
                    default: nil
                    }
                }.filter { store.records.parent(of: $0) != nil }
                if !placed.isEmpty { _ = try? store.commit(.removeItems(placed)) }
            }
        }
    }
}

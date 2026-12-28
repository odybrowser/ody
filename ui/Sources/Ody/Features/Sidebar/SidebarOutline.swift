import OdyDomain
import OdyIdentity

package struct SidebarOutline: Equatable, Sendable {
    package struct Row: Equatable, Sendable, Identifiable {
        package enum Kind: Equatable, Sendable {
            case tab(ContentID)
            case split([ContentID])
            case folder(isExpanded: Bool, isPeeked: Bool)
        }

        package let item: ItemID
        package let kind: Kind
        package let depth: Int
        package let parent: DropPlacement.List
        package let index: Int
        package let rootIndex: Int

        package init(
            item: ItemID, kind: Kind, depth: Int, parent: DropPlacement.List, index: Int, rootIndex: Int? = nil
        ) {
            self.item = item
            self.kind = kind
            self.depth = depth
            self.parent = parent
            self.index = index
            self.rootIndex = rootIndex ?? index
        }

        package var isFolder: Bool { item.folder != nil }

        package var isExpanded: Bool {
            if case .folder(true, _) = kind { true } else { false }
        }

        package var id: ItemID { item }

        package var contents: [ContentID] {
            switch kind {
            case .tab(let content): [content]
            case .split(let contents): contents
            case .folder: []
            }
        }
    }

    package let space: SpaceID
    package let pinned: [Row]
    package let ordinary: [Row]
    package let isPinnedCollapsed: Bool
    package let holdsPinned: Bool
    package let allowsPinning: Bool

    package init(
        space: SpaceID, pinned: [Row], ordinary: [Row], isPinnedCollapsed: Bool = false, holdsPinned: Bool? = nil,
        allowsPinning: Bool = true
    ) {
        self.space = space
        self.pinned = pinned
        self.ordinary = ordinary
        self.isPinnedCollapsed = isPinnedCollapsed
        self.holdsPinned = holdsPinned ?? !pinned.isEmpty
        self.allowsPinning = allowsPinning
    }

    package func row(_ item: ItemID) -> Row? { rows.first { $0.item == item } }

    package func ancestors(of row: Row) -> [Row] {
        guard let position = pinned.firstIndex(of: row) else { return [] }
        var found: [Row] = []
        var depth = row.depth
        for candidate in pinned[..<position].reversed() where candidate.depth < depth {
            found.append(candidate)
            depth = candidate.depth
        }
        return found
    }

    package func outermostClosed(over row: Row) -> Row? {
        ancestors(of: row).last { !$0.isExpanded }
    }

    package var rows: [Row] { pinned + ordinary }

    package var order: [ItemID] { rows.map(\.item) }

    package func row(showing content: ContentID) -> Row? {
        rows.first { $0.contents.contains(content) }
    }
}

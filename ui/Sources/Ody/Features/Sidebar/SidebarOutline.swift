import OdyDomain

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

        package init(item: ItemID, kind: Kind, depth: Int) {
            self.item = item
            self.kind = kind
            self.depth = depth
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

    package init(space: SpaceID, pinned: [Row], ordinary: [Row], isPinnedCollapsed: Bool = false) {
        self.space = space
        self.pinned = pinned
        self.ordinary = ordinary
        self.isPinnedCollapsed = isPinnedCollapsed
    }

    package var rows: [Row] { pinned + ordinary }

    package var order: [ItemID] { rows.map(\.item) }

    package func row(showing content: ContentID) -> Row? {
        rows.first { $0.contents.contains(content) }
    }
}

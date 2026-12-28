import Foundation
import OdyIdentity

package enum ItemID: Hashable, Sendable, Codable {
    case tab(TabID)
    case folder(FolderID)

    package var tab: TabID? {
        if case .tab(let id) = self { id } else { nil }
    }

    package var folder: FolderID? {
        if case .folder(let id) = self { id } else { nil }
    }
}

package enum ContainerKey: Hashable, Sendable, Codable {
    case favorites(SpaceID)
    case pinned(SpaceID)
    case ordinary(SpaceID, WindowID)

    package var space: SpaceID {
        switch self {
        case .favorites(let space), .pinned(let space), .ordinary(let space, _): space
        }
    }

    package var window: WindowID? {
        if case .ordinary(_, let window) = self { window } else { nil }
    }

    package var keepsAddress: Bool { window == nil }
}

package enum ParentID: Hashable, Sendable, Codable {
    case container(ContainerKey)
    case folder(FolderID)

    package var container: ContainerKey? {
        if case .container(let key) = self { key } else { nil }
    }

    package var folder: FolderID? {
        if case .folder(let id) = self { id } else { nil }
    }
}

package struct ItemPlace: Hashable, Sendable, Codable {
    package let item: ItemID
    package let parent: ParentID
    package let index: Int
    package let link: URL?

    package init(item: ItemID, parent: ParentID, index: Int, link: URL? = nil) {
        self.item = item
        self.parent = parent
        self.index = index
        self.link = link
    }
}

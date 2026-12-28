import OdyDomain
import OdyIdentity

package enum DropPlacement: Equatable, Sendable {
    package enum List: Hashable, Sendable {
        case pinned(SpaceID)
        case ordinary(SpaceID)
        case folder(FolderID)
    }

    case favorites(SpaceID, index: Int)
    case list(List, index: Int)
    case into(FolderID)
    case join(ItemID, last: Bool)
    case panes(PaneProposal)

    package var isFavorites: Bool {
        if case .favorites = self { true } else { false }
    }

    package var joined: ItemID? {
        if case .join(let row, _) = self { row } else { nil }
    }

    package var joinsLast: Bool {
        if case .join(_, true) = self { true } else { false }
    }

    package var entered: FolderID? {
        if case .into(let folder) = self { folder } else { nil }
    }
}

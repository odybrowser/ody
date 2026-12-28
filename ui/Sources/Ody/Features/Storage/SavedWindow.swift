import Foundation
import OdyIdentity

package struct SavedWindow: Identifiable, Hashable, Sendable, Codable {
    package struct Selected: Hashable, Sendable, Codable {
        package let tab: TabID
        package let focus: ContentID?

        package init(tab: TabID, focus: ContentID?) {
            self.tab = tab
            self.focus = focus
        }
    }

    package struct Recency: Hashable, Sendable, Codable {
        package var activeAt: Date?
        package var createdAt: Date?

        package init(activeAt: Date? = nil, createdAt: Date? = nil) {
            self.activeAt = activeAt
            self.createdAt = createdAt
        }

        package var latest: Date? { activeAt ?? createdAt }
    }

    package let id: WindowID
    package let kind: WindowKind
    package var shownSpace: SpaceID?
    package var selection: [SpaceID: Selected]
    package var expandedFolders: Set<FolderID> = []
    package var collapsedPinned: Set<SpaceID> = []
    package var recency: [ContentID: Recency] = [:]

    package init(id: WindowID, kind: WindowKind, shownSpace: SpaceID?, selection: [SpaceID: Selected] = [:]) {
        self.id = id
        self.kind = kind
        self.shownSpace = shownSpace
        self.selection = selection
    }
}

package struct ClosedWindow: Hashable, Sendable, Codable {
    package let window: SavedWindow
    package let closedAt: Date

    package init(window: SavedWindow, closedAt: Date) {
        self.window = window
        self.closedAt = closedAt
    }
}

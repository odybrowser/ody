import Foundation
import OdyDomain

package struct SavedWindow: Identifiable, Hashable, Sendable, Codable {
    package struct Selected: Hashable, Sendable, Codable {
        package let tab: TabID
        package let focus: ContentID?

        package init(tab: TabID, focus: ContentID?) {
            self.tab = tab
            self.focus = focus
        }
    }

    package let id: WindowID
    package let kind: WindowKind
    package var shownSpace: SpaceID?
    package var selection: [SpaceID: Selected]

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

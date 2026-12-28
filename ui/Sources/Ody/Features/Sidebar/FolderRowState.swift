import Foundation
import OdyIdentity

package struct FolderRowState: Equatable, Sendable {
    package struct Warning: Equatable, Sendable {
        package let symbol: String
        package let message: String

        package init(symbol: String, message: String) {
            self.symbol = symbol
            self.message = message
        }
    }

    package var folder: FolderID
    package var title: String
    package var icon: String?
    package var isManaged = false
    package var warning: Warning?
    package var isMultiSelected = false
    package var allowsHover = false
    package var previews = false
    package var hasTabs = false
    package var isEditing = false
    package var revealStart: Date?
    package var allowsMenu = false
    package var allowsCardMenu = false
    package var canNest = false
    package var holdsItems = false
    package var allowsGrouping = false
    package var home: SpaceID?
    package var destinations: [SpaceDestination] = []

    package init(folder: FolderID, title: String) {
        self.folder = folder
        self.title = title
    }

    package var displayTitle: String { title.isEmpty ? "Untitled" : title }
}

import Foundation
import OdyIdentity

package struct WindowMembership: Equatable, Sendable, Codable {
    package var shownSpace: SpaceID?
    package var selection: [SpaceID: ContentID]

    package init(shownSpace: SpaceID?, selection: [SpaceID: ContentID]) {
        self.shownSpace = shownSpace
        self.selection = selection
    }
}

package struct ClosedWindowRecord: Equatable, Sendable, Codable {
    package let window: WindowID
    package let closedAt: Date
    package let membership: WindowMembership
}

import Foundation
import OdyDomain

package struct WindowMembership: Equatable, Sendable, Codable {
    package var shownSpace: SpaceID?
    package var selection: [SpaceID: ContentID]

    package init(shownSpace: SpaceID?, selection: [SpaceID: ContentID]) {
        self.shownSpace = shownSpace
        self.selection = selection
    }
}

package struct ClosedWindowRecord: Equatable, Sendable, Codable {
    package static let limit = 10

    package let window: WindowID
    package let closedAt: Date
    package let membership: WindowMembership
    package let contents: [ContentKey]
}

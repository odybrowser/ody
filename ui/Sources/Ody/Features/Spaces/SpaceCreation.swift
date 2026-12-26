import Foundation
import OdyApplication
import OdyDomain

package struct SpaceCreation: Equatable, Sendable {
    package enum Phase: Sendable { case editing, animating }

    package var insertAfter: SpaceID?
    package var title = ""
    package var profile: ProfileID
    package var icon: String?
    package var styleEditor: SpaceStyleEditor
    package var phase = Phase.editing
    package var moving: [ItemID] = []

    package var name: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }
    package var canCreate: Bool { !name.isEmpty }
}

package struct SpaceStyling: Equatable, Sendable {
    package enum Origin: Sendable { case sidebar, library }

    package let space: SpaceID
    package let origin: Origin
    package var editor: SpaceStyleEditor
}

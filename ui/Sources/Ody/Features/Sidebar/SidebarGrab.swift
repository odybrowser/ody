import OdyDomain

package struct SidebarGrab: Equatable, Sendable {
    package enum Origin: Equatable, Sendable {
        case favorites
        case pinned
        case ordinary
    }

    package let lead: ItemID
    package let members: [ItemID]
    package let origin: Origin

    package init(lead: ItemID, members: [ItemID] = [], origin: Origin) {
        self.lead = lead
        self.members = members
        self.origin = origin
    }

    package var items: [ItemID] { members.isEmpty ? [lead] : members }
}

package enum DropPayload: Equatable, Sendable {
    case items(SidebarGrab)
    case link
}

import OdyIdentity

package struct PresentedPane: Identifiable, Hashable, Sendable, Codable {
    package let id: PaneID
    package let content: ContentID
    package let availability: PaneAvailability
    package let share: Double

    package init(id: PaneID, content: ContentID, availability: PaneAvailability, share: Double) {
        self.id = id
        self.content = content
        self.availability = availability
        self.share = share
    }
}

import Foundation
import IdentifiedCollections
import OdyIdentity

package struct Tab: Identifiable, Hashable, Sendable, Codable {
    package static let contentLimit = 4

    package let id: TabID
    package var contents: IdentifiedArrayOf<Content>
    package var layout: TabLayout?
    package var customTitle: String?
    package var icon: String?
    package var createdAt: Date?
    package var viewedAt: Date?
    package var liveLink: URL?

    package init(
        id: TabID, contents: IdentifiedArrayOf<Content>, layout: TabLayout? = nil, customTitle: String? = nil,
        icon: String? = nil, createdAt: Date? = nil, viewedAt: Date? = nil, liveLink: URL? = nil
    ) {
        self.id = id
        self.contents = contents
        self.layout = layout
        self.customTitle = customTitle
        self.icon = icon
        self.createdAt = createdAt
        self.viewedAt = viewedAt
        self.liveLink = liveLink
    }

    package var isSplit: Bool { contents.count > 1 }

    package var shares: [Double] {
        (layout ?? TabLayout()).shares(of: contents.ids.elements)
    }

    package mutating func settleLayout() {
        guard isSplit, var settled = layout else {
            layout = isSplit ? TabLayout() : nil
            return
        }
        settled.proportions = settled.proportions.filter { contents[id: $0.key] != nil }
        if settled.proportions.values.reduce(0, +) > 1.0001 { settled.proportions = [:] }
        layout = settled
    }
}

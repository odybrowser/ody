import Foundation

package struct ArchiveRecord: Identifiable, Hashable, Sendable, Codable {
    package enum Reason: String, Hashable, Sendable, Codable {
        case manual
        case auto
    }

    package enum Origin: Hashable, Sendable, Codable {
        case space(SpaceID)
        case standalone
        case little
    }

    package var content: Content
    package var title: String
    package let origin: Origin?
    package let archivedAt: Date
    package let reason: Reason

    package init(content: Content, title: String, origin: Origin?, archivedAt: Date, reason: Reason) {
        self.content = content
        self.title = title
        self.origin = origin
        self.archivedAt = archivedAt
        self.reason = reason
    }

    package var id: ArchiveEntryID { ArchiveEntryID(content.id.rawValue) }
}

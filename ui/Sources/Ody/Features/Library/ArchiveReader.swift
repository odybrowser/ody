import Foundation

package struct ArchiveEntry: Identifiable, Equatable, Sendable {
    package enum Reason: Hashable, Sendable { case manual, auto }
    package enum Source: Hashable, Sendable { case space(UUID), standaloneSidebar, littleWindow }

    package let id: UUID
    package let title: String
    package let address: String
    package let archivedAt: Date
    package let reason: Reason
    package let source: Source?

    package init(id: UUID, title: String, address: String, archivedAt: Date, reason: Reason, source: Source?) {
        self.id = id
        self.title = title
        self.address = address
        self.archivedAt = archivedAt
        self.reason = reason
        self.source = source
    }
}

package struct ArchiveSpace: Identifiable, Equatable, Sendable {
    package let id: UUID
    package let name: String
    package let icon: String?

    package init(id: UUID, name: String, icon: String?) {
        self.id = id
        self.name = name
        self.icon = icon
    }
}

@MainActor
package protocol ArchiveReader {
    var entries: [ArchiveEntry] { get }
    var spaces: [ArchiveSpace] { get }
}

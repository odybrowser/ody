import Foundation
import OdyIdentity

package struct TransferRecord: Identifiable, Hashable, Sendable, Codable {
    package enum Role: String, Hashable, Sendable, Codable {
        case source
        case destination
    }

    package enum Phase: String, Hashable, Sendable, Codable, Comparable {
        case staged
        case decided
        case published
        case finished

        private var order: Int {
            switch self {
            case .staged: 0
            case .decided: 1
            case .published: 2
            case .finished: 3
            }
        }

        package static func < (lhs: Phase, rhs: Phase) -> Bool { lhs.order < rhs.order }
    }

    package let id: MoveID
    package let role: Role
    package let peer: ProfileID
    package var phase: Phase
    package let tab: Tab
    package let destination: ContainerKey
    package let index: Int?
    package let original: ClosedTab?
    package let startedAt: Date

    package init(
        id: MoveID, role: Role, peer: ProfileID, phase: Phase, tab: Tab, destination: ContainerKey, index: Int?,
        original: ClosedTab?, startedAt: Date
    ) {
        self.id = id
        self.role = role
        self.peer = peer
        self.phase = phase
        self.tab = tab
        self.destination = destination
        self.index = index
        self.original = original
        self.startedAt = startedAt
    }

    package var isResolved: Bool { phase == .finished }

    package var spaces: Set<SpaceID> {
        switch role {
        case .source: Set([original?.root.space].compactMap { $0 })
        case .destination: [destination.space]
        }
    }

    package func advanced(to phase: Phase) -> TransferRecord {
        var record = self
        record.phase = phase
        return record
    }
}

import OdyDomain
import OdyIdentity

package enum TransferStep: String, Hashable, Sendable, Codable, CaseIterable {
    case prepare
    case approve
    case stage
    case decide
    case publish
    case acknowledge
    case retire
    case release
}

package enum TransferFailure: Error, Hashable, Sendable {
    case privateContext
    case sameContext
    case unavailable(ContextID)
    case reserved(TabID)
    case denied
    case rejected(EditRejection)
    case unsaved(ContextID)
    case unknown(MoveID)
    case committed(MoveID)
    case interrupted(MoveID)
    case outOfOrder(MoveID, TransferStep)

    package var isStorage: Bool {
        switch self {
        case .unsaved: true
        case .rejected(let rejection): rejection.reason == .storageBacklog
        default: false
        }
    }
}

package struct TransferResolution: Hashable, Sendable, Codable {
    package enum Action: String, Hashable, Sendable, Codable {
        case discardedStage
        case published
        case acknowledged
        case retired
        case released
        case deferred
    }

    package let move: MoveID
    package var actions: [Action]
}

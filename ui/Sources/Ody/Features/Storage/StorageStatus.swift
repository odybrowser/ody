import Foundation

package struct WriteFailure: Equatable, Sendable, Codable {
    package let revision: Revision
    package let attempts: Int
    package let reason: String
}

package struct WriteMetrics: Equatable, Sendable, Codable {
    package var writes = 0
    package var coalesced = 0
    package var failures = 0
    package var dropped = 0
    package var totalMilliseconds = 0.0
    package var longestMilliseconds = 0.0
}

package struct QueueStatus: Equatable, Sendable, Codable {
    package let name: String
    package let durableRevision: Revision
    package let pending: Int
    package let isBlocked: Bool
    package let failure: WriteFailure?
    package let metrics: WriteMetrics
}

package struct StorageStatus: Equatable, Sendable, Codable {
    package let queues: [QueueStatus]
    package let isFrozen: Bool
    package let unjournaled: Int

    package var isSaved: Bool { queues.allSatisfy { $0.pending == 0 } }
    package var failures: [WriteFailure] { queues.compactMap(\.failure) }
}

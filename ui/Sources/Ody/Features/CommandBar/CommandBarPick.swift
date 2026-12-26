import Foundation

package struct CommandBarPick: Codable, Equatable, Sendable {
    package static let promotionWindow: TimeInterval = 86_400

    package let key: String
    package let selectedAt: Date

    package init(key: String, selectedAt: Date) {
        self.key = key
        self.selectedAt = selectedAt
    }

    package func promotes(at now: Date) -> Bool { now.timeIntervalSince(selectedAt) <= Self.promotionWindow }
}

package struct CommandUsage: Codable, Equatable, Sendable {
    package static let maxExecuted = 15

    package var executed: [Date] = []
    package var frequency = 0

    package init() {}

    package mutating func record(at now: Date) {
        frequency += 1
        executed.append(now)
        if executed.count > Self.maxExecuted { executed.removeFirst(executed.count - Self.maxExecuted) }
    }
}

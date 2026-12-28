import Foundation

package struct UsageClock: Equatable, Sendable {
    package private(set) var reading: TimeInterval = 0
    package private(set) var isRunning: Bool
    private var since: Date

    package init(isRunning: Bool, at now: Date) {
        self.isRunning = isRunning
        since = now
    }

    package mutating func advance(to now: Date, longestStep: TimeInterval) {
        if isRunning { reading += min(max(0, now.timeIntervalSince(since)), longestStep) }
        since = now
    }

    package mutating func set(_ isRunning: Bool, at now: Date, longestStep: TimeInterval) {
        advance(to: now, longestStep: longestStep)
        self.isRunning = isRunning
    }
}

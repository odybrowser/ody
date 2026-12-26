import Foundation

package struct PreviewRefreshGate: Sendable {
    package static let interval: TimeInterval = 60

    package private(set) var refreshed: Date?

    package init() {}

    package func isDue(at now: Date, force: Bool = false) -> Bool {
        force || refreshed.map { now.timeIntervalSince($0) >= Self.interval } ?? true
    }

    package mutating func finished(at now: Date) { refreshed = now }
    package mutating func reset() { refreshed = nil }
}

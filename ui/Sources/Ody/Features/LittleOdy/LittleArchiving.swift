import Foundation

package enum AutoArchiveLittleArcThreshold: String, CaseIterable, Identifiable, Sendable {
    case twentySeconds, oneHour, sixHours, twelveHours

    package static let offered: [Self] = [.oneHour, .sixHours, .twelveHours]

    package var id: Self { self }

    package var seconds: TimeInterval {
        switch self {
        case .twentySeconds: 20
        case .oneHour: 3600
        case .sixHours: 6 * 3600
        case .twelveHours: 12 * 3600
        }
    }

    package var title: String {
        switch self {
        case .twentySeconds: "20 seconds"
        case .oneHour: "1 hour"
        case .sixHours: "6 hours"
        case .twelveHours: "12 hours"
        }
    }
}

package struct LittleIdleTab: Equatable, Sendable {
    package var lastActive: Date?
    package var isLive: Bool
    package var isInUse: Bool

    package init(lastActive: Date?, isLive: Bool, isInUse: Bool) {
        self.lastActive = lastActive
        self.isLive = isLive
        self.isInUse = isInUse
    }
}

package enum LittleIdle {
    package static func isIdle(_ tabs: [LittleIdleTab], since date: Date) -> Bool {
        guard !tabs.isEmpty else { return false }
        return tabs.allSatisfy { tab in
            guard let active = tab.lastActive, active < date else { return false }
            return !tab.isLive || !tab.isInUse
        }
    }
}

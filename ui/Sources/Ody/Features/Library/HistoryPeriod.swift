import Foundation

package enum HistoryPeriod: Hashable, CaseIterable, Sendable {
    case today, week, month

    package var title: String {
        switch self {
        case .today: "Today"
        case .week: "This Week"
        case .month: "This Month"
        }
    }

    private var days: Double {
        switch self {
        case .today: 1
        case .week: 7
        case .month: 30
        }
    }

    package func start(before now: Date) -> Date { now.addingTimeInterval(-days * 86_400) }
}

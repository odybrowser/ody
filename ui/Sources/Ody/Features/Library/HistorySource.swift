package enum HistorySource: String, Codable, CaseIterable, Sendable {
    case history, closedTabs

    package var title: String {
        switch self {
        case .history: "History"
        case .closedTabs: "Archive"
        }
    }

    package var chipTitle: String {
        switch self {
        case .history: "History"
        case .closedTabs: "Closed tabs"
        }
    }
}

import Foundation

package enum LiveFolderFetchInterval: Int, Codable, CaseIterable, Sendable {
    case quarterHour = 15
    case halfHour = 30
    case hour = 60
    case twoHours = 120
    case fourHours = 240
    case eightHours = 480

    package static let standard = halfHour

    package var title: String {
        switch self {
        case .quarterHour, .halfHour: "\(rawValue) minutes"
        case .hour: "1 hour"
        case .twoHours, .fourHours, .eightHours: "\(rawValue / 60) hours"
        }
    }

    package func wait(since lastFetch: Date?, scheduled: Date, attempted: Date?, now: Date) -> TimeInterval {
        let last = max(lastFetch ?? scheduled, attempted ?? .distantPast)
        return max(0, TimeInterval(rawValue * 60) - now.timeIntervalSince(last))
    }
}

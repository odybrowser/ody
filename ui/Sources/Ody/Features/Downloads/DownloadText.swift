import Foundation

package enum DownloadText {
    package static func subtitle(_ item: DownloadItem, opening: Bool) -> String {
        let from = item.sourceDomain.map { "from \($0)" }
        switch item.status {
        case .notStarted: return ""
        case .inProgress:
            if opening { return self.opening(item) }
            return (item.totalBytes ?? 0) > 0 ? progress(item) : ""
        case .paused: return ["Paused", from].compactMap { $0 }.joined(separator: " · ")
        case .failed: return "Failed to Download"
        case .cancelled: return ["Cancelled", from].compactMap { $0 }.joined(separator: " · ")
        case .finished: return [item.kind?.name ?? "Download", from].compactMap { $0 }.joined(separator: " ")
        }
    }

    package static func opening(_ item: DownloadItem) -> String {
        "Opening… (\(Int(item.fraction * 100))%)"
    }

    package static func progress(_ item: DownloadItem) -> String {
        let total = item.totalBytes ?? 0
        let unit = units.first { max(total, item.receivedBytes) >= $0.size } ?? units[units.count - 1]
        let number = { (bytes: Int64) in String(format: "%.\(unit.digits)f", Double(bytes) / Double(unit.size)) }
        let bytes = total > 0 ? "\(number(item.receivedBytes))/\(number(total))" : number(item.receivedBytes)
        return (["\(bytes) \(unit.name)"] + (item.secondsRemaining.map { [timeLeft($0)] } ?? []))
            .joined(separator: " · ")
    }

    package static func timeLeft(_ seconds: Int) -> String {
        switch seconds {
        case ..<60: "\(seconds)s"
        case ..<3600: "\(seconds / 60)m \(seconds % 60)s"
        default: "\(seconds / 3600)h \(seconds % 3600 / 60)m"
        }
    }

    package static func day(_ date: Date, now: Date = .now) -> String {
        let calendar = Calendar.current
        let days =
            calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now))
            .day ?? 0
        switch days {
        case ...0: return "Today"
        case 1: return "Yesterday"
        case ..<7: return "\(days) days ago"
        case ..<14: return "1 week ago"
        default: return "\(days / 7) weeks ago"
        }
    }

    package static func age(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter.localizedString(for: min(date, .now), relativeTo: .now)
    }

    private static let units: [(size: Int64, name: String, digits: Int)] = [
        (1_000_000_000, "GB", 1), (1_000_000, "MB", 1), (1000, "KB", 0), (1, "bytes", 0),
    ]
}

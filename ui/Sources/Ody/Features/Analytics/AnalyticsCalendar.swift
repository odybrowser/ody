import Foundation

package enum AnalyticsCalendar {
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        return calendar
    }()

    package static func day(of date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    package static func monday(of date: Date) -> String {
        day(of: calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? date)
    }

    package static func day(_ days: Int, before date: Date) -> String {
        day(of: calendar.date(byAdding: .day, value: -days, to: date) ?? date)
    }
}

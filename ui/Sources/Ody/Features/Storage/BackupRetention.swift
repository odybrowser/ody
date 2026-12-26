import Foundation

package struct BackupRetention: Sendable {
    package var todayLimit = 10
    package var calendar = Calendar.current

    package init() {}

    package func expired<ID: Hashable>(_ backups: [(id: ID, date: Date)], now: Date) -> [ID] {
        let today = calendar.startOfDay(for: now)
        guard let days = calendar.date(byAdding: .day, value: -10, to: today),
            let weeks = calendar.date(byAdding: .month, value: -1, to: days),
            let months = calendar.date(byAdding: .year, value: -1, to: weeks)
        else { return [] }
        var kept: [Calendar.Component: Set<Date>] = [:]
        var todays = 0
        var expired: [ID] = []
        for backup in backups.sorted(by: { $0.date > $1.date }) {
            var keep = false
            if backup.date >= today {
                todays += 1
                keep = todays <= todayLimit
            } else if let unit: Calendar.Component = backup.date >= days
                ? .day : backup.date >= weeks ? .weekOfYear : backup.date >= months ? .month : nil,
                let start = calendar.dateInterval(of: unit, for: backup.date)?.start
            {
                keep = kept[unit, default: []].insert(start).inserted
            }
            if !keep { expired.append(backup.id) }
        }
        return expired
    }
}

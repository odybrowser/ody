import Foundation

package enum AutoArchiveInactiveThreshold: String, CaseIterable, Identifiable {
    case twelveHours, twentyFourHours, sevenDays, thirtyDays

    package var id: Self { self }

    package var seconds: TimeInterval {
        switch self {
        case .twelveHours: 12 * 3600
        case .twentyFourHours: 24 * 3600
        case .sevenDays: 7 * 86400
        case .thirtyDays: 30 * 86400
        }
    }

    package var title: String {
        switch self {
        case .twelveHours: "12 hours"
        case .twentyFourHours: "24 hours"
        case .sevenDays: "7 days"
        case .thirtyDays: "30 days"
        }
    }

    package var label: String { self == .twelveHours ? "\(title) (default)" : title }
}

package enum AutoArchiveThresholds {
    private static let key = "autoArchiveTimeThreshold"
    private static let perProfileKey = "autoArchiveTimeThresholdsPerProfile"

    package static func threshold(for profileID: UUID) -> AutoArchiveInactiveThreshold {
        let defaults = UserDefaults.standard
        let name =
            defaults.dictionary(forKey: perProfileKey)?[profileID.uuidString] as? String ?? defaults.string(forKey: key)
        return name.flatMap(AutoArchiveInactiveThreshold.init) ?? .twelveHours
    }

    package static func set(_ threshold: AutoArchiveInactiveThreshold, for profileID: UUID, among profiles: [UUID])
        -> Bool
    {
        let defaults = UserDefaults.standard
        var entries = defaults.dictionary(forKey: perProfileKey) ?? [:]
        entries[profileID.uuidString] = threshold.rawValue
        defaults.set(entries, forKey: perProfileKey)
        if profiles.count > 1, Set(entries.values.compactMap { $0 as? String }).count > 1 { return true }
        defaults.set(threshold.rawValue, forKey: key)
        return false
    }

    package static func setForAll(_ threshold: AutoArchiveInactiveThreshold, profiles: [UUID]) {
        let defaults = UserDefaults.standard
        var entries = defaults.dictionary(forKey: perProfileKey) ?? [:]
        for profile in profiles { entries[profile.uuidString] = threshold.rawValue }
        defaults.set(entries, forKey: perProfileKey)
        defaults.set(threshold.rawValue, forKey: key)
    }
}

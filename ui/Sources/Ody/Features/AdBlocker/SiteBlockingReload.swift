package enum SiteBlockingReload {
    package static let title = "Reload webpage?"
    package static let accept = "Reload"

    package static func message(blocking: Bool) -> String {
        let reason = blocking ? "To remove ads and trackers" : "To update ad blocking settings"
        return "\(reason), Ody needs to reload this page. If you continue, changes you made may not be saved."
    }
}

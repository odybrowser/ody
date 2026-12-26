package struct AppUpdate: Equatable, Sendable {
    package var title: String
    package var bundleVersion: String
    package var displayVersionString: String

    package init(title: String, bundleVersion: String, displayVersionString: String) {
        self.title = title
        self.bundleVersion = bundleVersion
        self.displayVersionString = displayVersionString
    }
}

package enum UpdaterEvent: Sendable, Equatable {
    case didFindUpdate(AppUpdate)
    case didDownloadUpdate(AppUpdate)
    case didNotFindUpdate
    case didShowUpdate
    case didAbort
    case canCheckForUpdates(Bool)
}

package enum UpdateKind: String, Sendable, Codable {
    case manual, automatic
}

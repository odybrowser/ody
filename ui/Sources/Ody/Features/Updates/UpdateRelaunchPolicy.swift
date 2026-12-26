import Foundation

package enum UpdateBlocker: String, Sendable, CaseIterable {
    case activeTabs = "active_tabs_blocked_update"
    case incognitoWindows = "incognito_windows_with_web_contents_exist"
    case dialogVisible = "window_dialog_sheet_visible"
    case downloads = "downloads_in_progress"
    case appActive = "app_active"
    case offline = "internet_unreachable"
}

package struct UnattendedRestartFacts: Sendable {
    package var pagePreventsClosing: Bool
    package var incognitoPagesOpen: Bool
    package var dialogVisible: Bool
    package var downloadsRunning: Bool
    package var secondsSinceInput: TimeInterval
    package var isOnline: Bool

    package init(
        pagePreventsClosing: Bool, incognitoPagesOpen: Bool, dialogVisible: Bool, downloadsRunning: Bool,
        secondsSinceInput: TimeInterval, isOnline: Bool
    ) {
        self.pagePreventsClosing = pagePreventsClosing
        self.incognitoPagesOpen = incognitoPagesOpen
        self.dialogVisible = dialogVisible
        self.downloadsRunning = downloadsRunning
        self.secondsSinceInput = secondsSinceInput
        self.isOnline = isOnline
    }
}

package enum UpdateRelaunchPolicy {
    package static let inactivityDelay: TimeInterval = 120
    package static let requiredIdle: TimeInterval = 2

    package static func wasAwayLongEnough(from start: Date, to end: Date) -> Bool {
        end.timeIntervalSince(start) > inactivityDelay
    }

    package static func blockers(_ facts: UnattendedRestartFacts, ignoringIdle: Bool) -> [UpdateBlocker] {
        var found: [UpdateBlocker] = []
        if facts.pagePreventsClosing { found.append(.activeTabs) }
        if facts.incognitoPagesOpen { found.append(.incognitoWindows) }
        if facts.dialogVisible { found.append(.dialogVisible) }
        if facts.downloadsRunning { found.append(.downloads) }
        if !ignoringIdle, facts.secondsSinceInput < requiredIdle { found.append(.appActive) }
        if !facts.isOnline { found.append(.offline) }
        return found
    }

    package static func launchFollowsUpdate(
        hasUpdater: Bool, simulated: Bool, build: String?, lastBuild: String?, hasCheckedBefore: Bool
    ) -> Bool {
        guard hasUpdater, let build else { return simulated }
        guard let lastBuild else { return simulated || hasCheckedBefore }
        return simulated || lastBuild.compare(build, options: .numeric) == .orderedAscending
    }
}

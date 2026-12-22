import Foundation
import Observation

/// Arc's `SoftwareUpdate`: the update the updater has, and the restart that installs it.
@MainActor
@Observable
final class SoftwareUpdate {
    private(set) var availableUpdate: AppUpdate?
    /// Ody's own: false for an update the user put off in the window of a check they asked for. Arc's banner for
    /// that isn't traced.
    private(set) var isReadyToInstall = false
    /// Arc's `willSimulateRestart`: the update came from the Developer menu, and its restart only relaunches.
    private(set) var willSimulateRestart = false
    private(set) var canCheckForUpdates = true
    /// Arc's `updateSummaryBannerEligibilityState`, held for this launch only: a launch the banner was left
    /// untouched in is its last. Ody's own, as Arc's rule isn't traced.
    private(set) var showsUpdateSummary = false
    /// Arc's key, which the banner's box and General's switch both hold: the app restarts into a staged update by
    /// itself while the user is away. Off until turned on, as Arc's help article has it; what Arc registers is
    /// unknown.
    var shouldAutomaticallyUpdate = UserDefaults.standard.bool(forKey: "shouldAutomaticallyUpdateArc") {
        didSet { UserDefaults.standard.set(shouldAutomaticallyUpdate, forKey: "shouldAutomaticallyUpdateArc") }
    }
    /// Arc's `updateTerminationCanceled`: a restart into the update that was turned away is tried again after the
    /// next time away, whatever the preference says.
    private(set) var updateTerminationCanceled = false
    @ObservationIgnored private var isRelaunching = false
    @ObservationIgnored private let client: SoftwareUpdaterClient
    @ObservationIgnored private let relaunch: () -> Void

    init(client: SoftwareUpdaterClient, relaunch: @escaping () -> Void) {
        self.client = client
        self.relaunch = relaunch
    }

    func setUp() {
        // Read on every launch, whatever else is true, so the key never outlives the launch it was set for.
        let followsAutomaticUpdate = Self.launchFollowsAutomaticUpdate
        showsUpdateSummary = Self.launchFollowsUpdate(hasUpdater: !client.isDisabled()) || followsAutomaticUpdate
        guard !client.isDisabled() else { return }
        Task {
            for await action in client.delegate() {
                switch action {
                case .didFindUpdate(let update):
                    if !isReadyToInstall { availableUpdate = update }
                case .didDownloadUpdate(let update):
                    availableUpdate = update
                    isReadyToInstall = true
                    willSimulateRestart = false
                case .didNotFindUpdate, .didShowUpdate:
                    if !isReadyToInstall { availableUpdate = nil }
                case .didAbort:
                    if isReadyToInstall, !willSimulateRestart {
                        availableUpdate = nil
                        isReadyToInstall = false
                        // Ody's own: an install that failed before the quit is no restart under way.
                        isRelaunching = false
                        UserDefaults.standard.removeObject(forKey: Self.automaticUpdateWillRelaunchAppKey)
                    }
                case .canCheckForUpdates(let canCheck):
                    canCheckForUpdates = canCheck
                }
            }
        }
        client.setupScheduledUpdateCheck()
    }

    /// Arc's `performUpdate(.automatic / .manual)`.
    enum UpdateKind { case manual, automatic }

    func performUpdate(_ kind: UpdateKind) {
        guard isReadyToInstall else {
            availableUpdate = nil
            return client.downloadUpdate()
        }
        if kind == .automatic { UserDefaults.standard.set(true, forKey: Self.automaticUpdateWillRelaunchAppKey) }
        isRelaunching = true
        updateTerminationCanceled = false
        guard willSimulateRestart else {
            Task { _ = await client.installAndQuit() }
            return
        }
        UserDefaults.standard.set(true, forKey: Self.simulatedUpdateKey)
        relaunch()
    }

    /// Arc's `updateRelaunchCancelled`. Ody's own: the launch after a later quit is no update's relaunch.
    func updateRelaunchCancelled() {
        guard isRelaunching else { return }
        isRelaunching = false
        updateTerminationCanceled = true
        UserDefaults.standard.removeObject(forKey: Self.automaticUpdateWillRelaunchAppKey)
    }

    /// Arc's first checks before an unattended restart: an update is staged, and the preference is on or an earlier
    /// restart was turned away.
    var canRestartUnattended: Bool {
        isReadyToInstall && !isRelaunching && (shouldAutomaticallyUpdate || updateTerminationCanceled)
    }

    var hasUpdater: Bool { !client.isDisabled() }

    func dismissUpdateSummary() { showsUpdateSummary = false }

    /// Ody's own stand-in for Arc's release notes page.
    static let releasesURL = URL(string: "https://github.com/odybrowser/ody/releases")!

    private static let lastLaunchedBuildKey = "lastLaunchedBundleVersion"
    private static let simulatedUpdateKey = "simulatedUpdateCompleted"
    nonisolated private static let automaticUpdateWillRelaunchAppKey = "automaticUpdateWillRelaunchApp"

    /// Arc's key, set before an unattended restart: the launch that follows brings the last session and the Little
    /// windows back, and clears it.
    nonisolated static let launchFollowsAutomaticUpdate = takeAutomaticUpdateRelaunch()

    nonisolated private static func takeAutomaticUpdateRelaunch() -> Bool {
        let follows = UserDefaults.standard.bool(forKey: automaticUpdateWillRelaunchAppKey)
        UserDefaults.standard.removeObject(forKey: automaticUpdateWillRelaunchAppKey)
        return follows
    }

    /// Ody's own rule, as Arc's isn't traced: this build's number is above the one the last launch recorded. A build
    /// from before the record leaves none, and neither does a fresh install; Sparkle's last check time, which only
    /// a build that has run before has, tells them apart, so this runs before the updater starts. A `scripts/run.sh`
    /// build shares the packaged one's defaults under a number of its own and stays out of the record.
    private static func launchFollowsUpdate(hasUpdater: Bool) -> Bool {
        let defaults = UserDefaults.standard
        let simulated = defaults.bool(forKey: simulatedUpdateKey)
        defaults.removeObject(forKey: simulatedUpdateKey)
        guard hasUpdater, let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String else {
            return simulated
        }
        let last = defaults.string(forKey: lastLaunchedBuildKey)
        defaults.set(build, forKey: lastLaunchedBuildKey)
        guard let last else { return simulated || defaults.object(forKey: "SULastCheckTime") != nil }
        return simulated || last.compare(build, options: .numeric) == .orderedAscending
    }

    func checkForUpdates() { client.checkForUpdates() }

    /// Arc's `checkForUpdatesMenuTitle`.
    var checkForUpdatesMenuTitle: String {
        if isReadyToInstall { return "Update Available…" }
        return canCheckForUpdates ? "Check for Updates…" : "Updating…"
    }

    /// Sparkle's rule for its menu item, which an update that is ready passes by. Ody's own: never in a build that
    /// has no updater.
    var checkForUpdatesMenuItemEnabled: Bool {
        isReadyToInstall || canCheckForUpdates && !client.isDisabled()
    }

    func applicationWasAskedToQuit() { client.applicationWasAskedToQuit() }

    func simulateUpdateAvailable() {
        willSimulateRestart = true
        isReadyToInstall = true
        availableUpdate = AppUpdate(title: "Simulated update", bundleVersion: "0", displayVersionString: "0")
    }

    /// As Arc's `AppData+SidebarBanner` builds its newer update banner, with its words.
    var sidebarBanner: SidebarBanner.Content? {
        guard availableUpdate != nil else {
            return showsUpdateSummary
                ? .updateSummary(
                    .init(title: "Update Complete!", narrowTitle: "Updated!", actionTitle: "See What's New")) : nil
        }
        let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Ody"
        return .updateAvailableV2(
            .init(
                title: "New \(name) Version Available",
                primaryButtonTitle: isReadyToInstall ? "Restart and Update" : "Download Update",
                autoUpdateEnabled: shouldAutomaticallyUpdate, autoUpdateFeatureEnabled: true))
    }
}

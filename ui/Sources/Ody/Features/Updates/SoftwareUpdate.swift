import Foundation
import Observation

@MainActor
@Observable
package final class SoftwareUpdate {
    package private(set) var state = UpdateState()
    package private(set) var showsUpdateSummary = false
    package var shouldAutomaticallyUpdate = UserDefaults.standard.bool(forKey: "shouldAutomaticallyUpdateArc") {
        didSet { UserDefaults.standard.set(shouldAutomaticallyUpdate, forKey: "shouldAutomaticallyUpdateArc") }
    }
    @ObservationIgnored package var client: SoftwareUpdaterClient
    @ObservationIgnored package var quit: () -> Void = {}
    @ObservationIgnored package var relaunch: () -> Void = {}

    package init(client: SoftwareUpdaterClient) { self.client = client }

    package var availableUpdate: AppUpdate? { state.availableUpdate }
    package var isReadyToInstall: Bool { state.isReadyToInstall }
    package var hasUpdater: Bool { !client.isDisabled() }
    package var canRestartUnattended: Bool { state.canRestartUnattended(preferred: shouldAutomaticallyUpdate) }
    package var checkForUpdatesMenuTitle: String { state.checkForUpdatesMenuTitle }
    package var checkForUpdatesMenuItemEnabled: Bool { state.isCheckForUpdatesEnabled(hasUpdater: hasUpdater) }

    package var sidebarBanner: UpdateBanner? {
        state.banner(
            appName: Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Ody",
            showsSummary: showsUpdateSummary, automatic: shouldAutomaticallyUpdate)
    }

    package func setUp() {
        let followsAutomaticUpdate = Self.launchFollowsAutomaticUpdate
        showsUpdateSummary = Self.launchFollowsUpdate(hasUpdater: hasUpdater) || followsAutomaticUpdate
        guard hasUpdater else { return }
        Task {
            for await event in client.delegate() {
                if state.receive(event) {
                    UserDefaults.standard.removeObject(forKey: Self.automaticUpdateWillRelaunchAppKey)
                }
            }
        }
        client.setupScheduledUpdateCheck()
    }

    package func performUpdate(_ kind: UpdateKind) {
        let isReady = state.isReadyToInstall
        let step = state.perform()
        if isReady, kind == .automatic {
            UserDefaults.standard.set(true, forKey: Self.automaticUpdateWillRelaunchAppKey)
        }
        switch step {
        case .download: client.downloadUpdate()
        case .install: Task { _ = await client.installAndQuit() }
        case .quitToRelaunch: quit()
        }
    }

    package func quitCommitted() {
        guard state.relaunchesWhenQuitCommits else { return }
        UserDefaults.standard.set(true, forKey: Self.simulatedUpdateKey)
        relaunch()
    }

    package func updateRelaunchCancelled() {
        if state.relaunchCancelled() {
            UserDefaults.standard.removeObject(forKey: Self.automaticUpdateWillRelaunchAppKey)
        }
    }

    package func dismissUpdateSummary() { showsUpdateSummary = false }
    package func checkForUpdates() { client.checkForUpdates() }
    package func applicationWasAskedToQuit() { client.applicationWasAskedToQuit() }
    package func simulateUpdateAvailable() { state.simulate() }

    package static let releasesURL = URL(string: "https://github.com/odybrowser/ody/releases")!

    nonisolated private static let lastLaunchedBuildKey = "lastLaunchedBundleVersion"
    private static let simulatedUpdateKey = "simulatedUpdateCompleted"
    nonisolated private static let automaticUpdateWillRelaunchAppKey = "automaticUpdateWillRelaunchApp"

    package nonisolated static let launchFollowsAutomaticUpdate = takeAutomaticUpdateRelaunch()
    package nonisolated static let buildBeforeLaunch = UserDefaults.standard.string(forKey: lastLaunchedBuildKey)

    nonisolated private static func takeAutomaticUpdateRelaunch() -> Bool {
        let follows = UserDefaults.standard.bool(forKey: automaticUpdateWillRelaunchAppKey)
        UserDefaults.standard.removeObject(forKey: automaticUpdateWillRelaunchAppKey)
        return follows
    }

    private static func launchFollowsUpdate(hasUpdater: Bool) -> Bool {
        let defaults = UserDefaults.standard
        let simulated = defaults.bool(forKey: simulatedUpdateKey)
        defaults.removeObject(forKey: simulatedUpdateKey)
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
        let last = buildBeforeLaunch
        if hasUpdater, let build { defaults.set(build, forKey: lastLaunchedBuildKey) }
        return UpdateRelaunchPolicy.launchFollowsUpdate(
            hasUpdater: hasUpdater, simulated: simulated, build: build, lastBuild: last,
            hasCheckedBefore: defaults.object(forKey: "SULastCheckTime") != nil)
    }
}

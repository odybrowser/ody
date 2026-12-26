import Foundation
import Observation
import OdyApplication

@MainActor
@Observable
final class SoftwareUpdate {
    private(set) var state = UpdateState()
    private(set) var showsUpdateSummary = false
    var shouldAutomaticallyUpdate = UserDefaults.standard.bool(forKey: "shouldAutomaticallyUpdateArc") {
        didSet { UserDefaults.standard.set(shouldAutomaticallyUpdate, forKey: "shouldAutomaticallyUpdateArc") }
    }
    @ObservationIgnored var client: SoftwareUpdaterClient
    @ObservationIgnored var quit: () -> Void = {}
    @ObservationIgnored var relaunch: () -> Void = {}

    init(client: SoftwareUpdaterClient) { self.client = client }

    var availableUpdate: AppUpdate? { state.availableUpdate }
    var isReadyToInstall: Bool { state.isReadyToInstall }
    var hasUpdater: Bool { !client.isDisabled() }
    var canRestartUnattended: Bool { state.canRestartUnattended(preferred: shouldAutomaticallyUpdate) }
    var checkForUpdatesMenuTitle: String { state.checkForUpdatesMenuTitle }
    var checkForUpdatesMenuItemEnabled: Bool { state.isCheckForUpdatesEnabled(hasUpdater: hasUpdater) }

    var sidebarBanner: UpdateBanner? {
        state.banner(
            appName: Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Ody",
            showsSummary: showsUpdateSummary, automatic: shouldAutomaticallyUpdate)
    }

    func setUp() {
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

    func performUpdate(_ kind: UpdateKind) {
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

    func quitCommitted() {
        guard state.relaunchesWhenQuitCommits else { return }
        UserDefaults.standard.set(true, forKey: Self.simulatedUpdateKey)
        relaunch()
    }

    func updateRelaunchCancelled() {
        if state.relaunchCancelled() {
            UserDefaults.standard.removeObject(forKey: Self.automaticUpdateWillRelaunchAppKey)
        }
    }

    func dismissUpdateSummary() { showsUpdateSummary = false }
    func checkForUpdates() { client.checkForUpdates() }
    func applicationWasAskedToQuit() { client.applicationWasAskedToQuit() }
    func simulateUpdateAvailable() { state.simulate() }

    static let releasesURL = URL(string: "https://github.com/odybrowser/ody/releases")!

    private static let lastLaunchedBuildKey = "lastLaunchedBundleVersion"
    private static let simulatedUpdateKey = "simulatedUpdateCompleted"
    nonisolated private static let automaticUpdateWillRelaunchAppKey = "automaticUpdateWillRelaunchApp"

    nonisolated static let launchFollowsAutomaticUpdate = takeAutomaticUpdateRelaunch()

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
        let last = defaults.string(forKey: lastLaunchedBuildKey)
        if hasUpdater, let build { defaults.set(build, forKey: lastLaunchedBuildKey) }
        return UpdateRelaunchPolicy.launchFollowsUpdate(
            hasUpdater: hasUpdater, simulated: simulated, build: build, lastBuild: last,
            hasCheckedBefore: defaults.object(forKey: "SULastCheckTime") != nil)
    }
}

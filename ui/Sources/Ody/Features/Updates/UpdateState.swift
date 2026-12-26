package struct UpdateState: Sendable, Equatable {
    package enum Step: Sendable, Equatable {
        case download, install, quitToRelaunch
    }

    package private(set) var availableUpdate: AppUpdate?
    package private(set) var isReadyToInstall = false
    package private(set) var willSimulateRestart = false
    package private(set) var canCheckForUpdates = true
    package private(set) var updateTerminationCanceled = false
    package private(set) var isRelaunching = false

    package init() {}

    package mutating func receive(_ event: UpdaterEvent) -> Bool {
        switch event {
        case .didFindUpdate(let update):
            if !isReadyToInstall { availableUpdate = update }
        case .didDownloadUpdate(let update):
            availableUpdate = update
            isReadyToInstall = true
            willSimulateRestart = false
        case .didNotFindUpdate, .didShowUpdate:
            if !isReadyToInstall { availableUpdate = nil }
        case .didAbort:
            guard isReadyToInstall, !willSimulateRestart else { return false }
            availableUpdate = nil
            isReadyToInstall = false
            isRelaunching = false
            return true
        case .canCheckForUpdates(let canCheck):
            canCheckForUpdates = canCheck
        }
        return false
    }

    package mutating func simulate() {
        willSimulateRestart = true
        isReadyToInstall = true
        availableUpdate = AppUpdate(title: "Simulated update", bundleVersion: "0", displayVersionString: "0")
    }

    package mutating func perform() -> Step {
        guard isReadyToInstall else {
            availableUpdate = nil
            return .download
        }
        isRelaunching = true
        updateTerminationCanceled = false
        return willSimulateRestart ? .quitToRelaunch : .install
    }

    package mutating func relaunchCancelled() -> Bool {
        guard isRelaunching else { return false }
        isRelaunching = false
        updateTerminationCanceled = true
        return true
    }

    package var relaunchesWhenQuitCommits: Bool { isRelaunching && willSimulateRestart }

    package func canRestartUnattended(preferred: Bool) -> Bool {
        isReadyToInstall && !isRelaunching && (preferred || updateTerminationCanceled)
    }

    package var checkForUpdatesMenuTitle: String {
        if isReadyToInstall { return "Update Available…" }
        return canCheckForUpdates ? "Check for Updates…" : "Updating…"
    }

    package func isCheckForUpdatesEnabled(hasUpdater: Bool) -> Bool {
        isReadyToInstall || canCheckForUpdates && hasUpdater
    }
}

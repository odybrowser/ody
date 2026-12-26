#if DEBUG
    import AppKit
    import OdyApplication

    @MainActor
    final class UpdateRehearsalRig {
        static let shared = UpdateRehearsalRig()

        private var continuation: AsyncStream<UpdaterEvent>.Continuation?
        private(set) var calls: [String] = []
        private(set) var relaunches = 0
        private(set) weak var updates: SoftwareUpdate?
        var unattended: UnattendedRestart?

        func install(on updates: SoftwareUpdate) {
            let (stream, continuation) = AsyncStream.makeStream(of: UpdaterEvent.self)
            self.continuation = continuation
            self.updates = updates
            updates.client = SoftwareUpdaterClient(
                isDisabled: { false }, delegate: { stream },
                setupScheduledUpdateCheck: { [weak self] in self?.calls.append("schedule") },
                checkForUpdates: { [weak self] in self?.calls.append("check") },
                downloadUpdate: { [weak self] in self?.calls.append("download") },
                installAndQuit: { [weak self] in
                    self?.calls.append("install")
                    RunLoop.main.perform { MainActor.assumeIsolated { NSApplication.shared.terminate(nil) } }
                    return true
                },
                applicationWasAskedToQuit: { [weak self] in self?.calls.append("askedToQuit") })
            updates.relaunch = { [weak self] in
                self?.relaunches += 1
                try? Data().write(to: AppEngine.dataDirectory.appendingPathComponent("relaunch-requested"))
            }
        }

        func send(_ event: UpdaterEvent) { continuation?.yield(event) }
    }

    extension ServiceRehearsal {
        func updates(_ action: String, value: String?) async throws -> Outcome {
            let rig = UpdateRehearsalRig.shared
            guard let updates = rig.updates else { throw Failure("no scripted updater") }
            let update = AppUpdate(title: "Synthetic 9.9.9", bundleVersion: "999", displayVersionString: "9.9.9")
            switch action {
            case "state": break
            case "simulate": updates.simulateUpdateAvailable()
            case "event":
                let event: UpdaterEvent? =
                    switch value {
                    case "found": .didFindUpdate(update)
                    case "downloaded": .didDownloadUpdate(update)
                    case "notFound": .didNotFindUpdate
                    case "shown": .didShowUpdate
                    case "abort": .didAbort
                    case "busy": .canCheckForUpdates(false)
                    case "idle": .canCheckForUpdates(true)
                    default: nil
                    }
                guard let event else { throw Failure("unknown updater event") }
                rig.send(event)
                try? await Task.sleep(for: .milliseconds(150))
            case "perform":
                guard let kind = value.flatMap(UpdateKind.init(rawValue:)) else { throw Failure("unknown kind") }
                RunLoop.main.perform { MainActor.assumeIsolated { updates.performUpdate(kind) } }
                try? await Task.sleep(for: .milliseconds(150))
            case "away":
                rig.unattended?.userWasAway(ignoringUserIdle: value == "ignoreIdle")
                try? await Task.sleep(for: .milliseconds(900))
            case "setAutomatic": updates.shouldAutomaticallyUpdate = value == "true"
            case "dismissSummary": updates.dismissUpdateSummary()
            case "check": updates.checkForUpdates()
            default: throw Failure("unknown updates action \(action)")
            }
            var outcome = Outcome()
            let state = updates.state
            var banner = "none"
            switch updates.sidebarBanner {
            case .updateAvailableV2(let shown): banner = "\(shown.title) [\(shown.primaryButtonTitle)]"
            case .updateSummary(let shown): banner = "\(shown.title) [\(shown.actionTitle)]"
            case nil: break
            }
            let defaults = UserDefaults.standard
            outcome.notes = [
                "available": state.availableUpdate?.title ?? "none",
                "ready": "\(state.isReadyToInstall)", "simulated": "\(state.willSimulateRestart)",
                "relaunching": "\(state.isRelaunching)", "turnedAway": "\(state.updateTerminationCanceled)",
                "banner": banner, "menu": updates.checkForUpdatesMenuTitle,
                "menuEnabled": "\(updates.checkForUpdatesMenuItemEnabled)",
                "unattended": "\(updates.canRestartUnattended)", "automatic": "\(updates.shouldAutomaticallyUpdate)",
                "calls": rig.calls.joined(separator: " "), "relaunches": "\(rig.relaunches)",
                "blockers": rig.unattended?.lastBlockers.map { $0.map(\.rawValue).joined(separator: " ") } ?? "unasked",
                "automaticMark": "\(defaults.bool(forKey: "automaticUpdateWillRelaunchApp"))",
                "simulatedMark": "\(defaults.bool(forKey: "simulatedUpdateCompleted"))",
            ]
            return outcome
        }
    }
#endif

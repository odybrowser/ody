import AppKit
import Network
import ODK
import OdyApplication
import OdyUpdates

extension ApplicationDelegate {
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        quitScheduled = false
        guard !quit.isActive else { return .terminateCancel }
        Task {
            if await quit.request() == true {
                engine.terminate()
            } else {
                sender.reply(toApplicationShouldTerminate: false)
            }
        }
        return .terminateLater
    }

    func makeQuit() -> QuitCoordinator {
        let runtime = app.runtime
        return QuitCoordinator(
            dependencies: QuitDependencies(
                quitRequested: { [updates, storageNotice] in
                    storageNotice.dismiss()
                    updates.applicationWasAskedToQuit()
                },
                confirmsCancellingDownloads: { [weak self] in await self?.confirmsCancellingDownloads() ?? true },
                flush: { [app] in app.flushForQuit() },
                askToLeave: { await runtime.askToLeaveForQuit() },
                leaveCoversEveryPage: { runtime.leaveCoversEveryPage },
                stayed: { [updates] in updates.updateRelaunchCancelled() },
                captureFinalState: { [app, quitPeeks] in quitPeeks.capture(in: app) },
                discardFinalState: { [app, quitPeeks] in quitPeeks.takeBack(in: app) },
                resolve: { [quitFailure] in
                    runtime.waitedForQuit()
                    return await quitFailure.resolve($0)
                },
                cancelLeave: { runtime.cancelLeaveForQuit() },
                commit: { [weak self] in self?.commitQuit() }))
    }

    private func commitQuit() {
        app.isQuitting = true
        app.runtime.beginShutdown()
        autoArchive.stop()
        app.optimizer.stop()
        app.freeze()
        app.downloads.stop()
        engine.saveSessionsForQuit()
        updates.quitCommitted()
    }

    private func confirmsCancellingDownloads() async -> Bool {
        guard !app.downloads.running.isEmpty else { return true }
        return await quitDownloads.confirms()
    }

    func unattendedRestartFacts() async -> UnattendedRestartFacts {
        let scopes = app.windows.all
        return UnattendedRestartFacts(
            pagePreventsClosing: scopes.contains { $0.front.preventsClosing },
            incognitoPagesOpen: scopes.contains { $0.kind == .incognito && !$0.pages.contents.isEmpty },
            dialogVisible: NSApplication.shared.modalWindow != nil
                || NSApplication.shared.windows.contains { $0.attachedSheet != nil }
                || scopes.contains { $0.features.shownDialog != nil },
            downloadsRunning: !app.downloads.running.isEmpty,
            secondsSinceInput: CGEventSource.secondsSinceLastEventType(
                .combinedSessionState, eventType: CGEventType(rawValue: ~0)!),
            isOnline: await Self.isInternetReachable())
    }

    private static func isInternetReachable() async -> Bool {
        let monitor = NWPathMonitor()
        defer { monitor.cancel() }
        for await path in monitor { return path.status == .satisfied }
        return false
    }

    @objc func quit(_ sender: Any?) {
        if let key = windows.controllers.first(where: { $0.window?.isKeyWindow == true }),
            key.scope.little?.isPresented == false
        {
            key.scope.closeUnasked()
        }
        guard QuitWarning.isOn else { return terminateFromRunLoop() }
        guard !askingToQuit else { return }
        askingToQuit = true
        let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Ody"
        let alert = NSAlert()
        alert.messageText = "Quit \(name)?"
        alert.addButton(withTitle: "Quit")
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Quit, and don't ask again")
        let answer: @MainActor (NSApplication.ModalResponse) -> Void = { [weak self] response in
            self?.askingToQuit = false
            guard response != .alertSecondButtonReturn else { return }
            if response == .alertThirdButtonReturn { QuitWarning.isOn = false }
            self?.terminateFromRunLoop()
        }
        if let window = NSApplication.shared.keyWindow ?? NSApplication.shared.mainWindow {
            alert.beginSheetModal(for: window) { response in MainActor.assumeIsolated { answer(response) } }
        } else {
            answer(alert.runModal())
        }
    }

    func terminateFromRunLoop() {
        guard !quitScheduled, !quit.isActive else { return }
        quitScheduled = true
        NSApplication.shared.perform(#selector(NSApplication.terminate(_:)), with: nil, afterDelay: 0)
    }
}

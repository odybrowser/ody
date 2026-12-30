import AppKit
import ODK
import OdyApplication
import OdyIdentity
import OdyUpdates

extension ApplicationDelegate {
    @objc func newWindow(_ sender: Any?) { windows.openRegular() }

    @objc func blankWindow(_ sender: Any?) {
        windows.open(WindowRequest(kind: .standalone, profile: windows.lastProfile))
    }

    @objc func createNewWindow() {
        windows.openRegular()
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    @objc func createNewIncognitoWindow() {
        newIncognitoWindow(nil)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    @objc func showAllLittleWindows() {
        for case let little as LittleBrowserWindow in windows.controllers.map(\.window) {
            little.show(on: nil, isNew: false)
        }
    }

    @objc func closeAllLittleWindows() {
        for controller in windows.controllers where controller.scope.kind == .little {
            controller.window?.performClose(nil)
        }
    }

    @objc func newLittleBrowserWindow(_ sender: Any?) {
        app.windows.all.first { $0.usage.isCounted }?.usage.note(.feature(.littleOdy))
        windows.openLittle(.mainMenu, profile: nil)
    }

    @objc func newIncognitoWindow(_ sender: Any?) {
        guard !windows.incognitoDisabled else {
            return NSLog("Ody: attempted to create an incognito window but incognito is disabled.")
        }
        windows.open(WindowRequest(kind: .incognito, profile: windows.lastProfile))
    }

    @objc func showAbout(_ sender: Any?) {
        let info = Bundle.main.infoDictionary ?? [:]
        var version =
            "\(info["CFBundleShortVersionString"] as? String ?? "") (\(info["CFBundleVersion"] as? String ?? ""))"
        if let chromium = engine.chromiumVersion { version += "\nChromium Engine Version \(chromium)" }
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationVersion: version, .version: "", NSApplication.AboutPanelOptionKey(rawValue: "Copyright"): "",
        ])
    }

    @objc func showPreferences(_ sender: Any?) { settings.showWindow(nil) }

    @objc func setAsDefaultBrowser(_ sender: Any?) {
        Task {
            for scheme in ["http", "https"] {
                try? await NSWorkspace.shared.setDefaultApplication(
                    at: Bundle.main.bundleURL, toOpenURLsWithScheme: scheme)
            }
        }
    }

    @objc func checkForUpdates(_ sender: Any?) {
        guard updates.isReadyToInstall else { return updates.checkForUpdates() }
        let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Ody"
        let alert = NSAlert()
        alert.messageText = "\(name) is ready to update!"
        alert.informativeText = "Restart required."
        alert.addButton(withTitle: "Restart")
        alert.addButton(withTitle: "Cancel")
        guard let window = NSApplication.shared.keyWindow ?? NSApplication.shared.mainWindow else {
            if alert.runModal() == .alertFirstButtonReturn { updates.performUpdate(.manual) }
            return
        }
        alert.beginSheetModal(for: window) { [updates] response in
            if response == .alertFirstButtonReturn {
                MainActor.assumeIsolated { updates.performUpdate(.manual) }
            }
        }
    }

    @objc func toggleToolbar(_ sender: Any?) { PageToolbar.isShown.toggle() }
    @objc func setAutomaticAppearance(_ sender: Any?) { AppAppearance.set(nil) }
    @objc func setLightAppearance(_ sender: Any?) { AppAppearance.set(.aqua) }
    @objc func setDarkAppearance(_ sender: Any?) { AppAppearance.set(.darkAqua) }
    @objc func restoreData(_ sender: Any?) { restoreData.show() }
    @objc func simulateSoftwareUpdate(_ sender: Any?) { updates.simulateUpdateAvailable() }
    @objc func simulateTimeAway(_ sender: Any?) { unattendedRestart.userWasAway(ignoringUserIdle: true) }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        let appearances: [Selector: NSAppearance.Name?] = [
            #selector(setAutomaticAppearance(_:)): nil, #selector(setLightAppearance(_:)): .aqua,
            #selector(setDarkAppearance(_:)): .darkAqua,
        ]
        let inSettings = NSApplication.shared.keyWindow?.windowController is SettingsWindowController
        if let action = item.action, let name = appearances[action] {
            item.state = AppAppearance.current == name ? .on : .off
            return !inSettings
        }
        if item.action == #selector(blankWindow(_:)) { return !inSettings }
        if item.action == #selector(newIncognitoWindow(_:)) { return !inSettings && !windows.incognitoDisabled }
        if item.action == #selector(checkForUpdates(_:)) {
            item.title = updates.checkForUpdatesMenuTitle
            return updates.checkForUpdatesMenuItemEnabled
        }
        if item.action == #selector(showAllLittleWindows) || item.action == #selector(closeAllLittleWindows) {
            return app.windows.all.contains { $0.kind == .little }
        }
        if item.action == #selector(toggleToolbar(_:)) {
            item.title = PageToolbar.isShown ? "Hide Toolbar" : "Show Toolbar"
            let controller = NSApplication.shared.keyWindow?.windowController as? BrowserWindowController
            return (controller?.scope.selection.presented.count ?? 0) < 2
        }
        return true
    }

    @objc func importBrowserData(_ sender: Any?) {
        if let importWindow { return importWindow.makeKeyAndOrderFront(nil) }
        guard let scope = windows.frontRegular ?? windows.openRegular(WindowRequest(isEmpty: true)),
            let window = scope.window, window.attachedSheet == nil
        else { return }
        scope.bringToFront()
        importWindow = window
        var relaunches = false
        var succeeded = false
        let ended = { [weak self, weak scope] in
            self?.importWindow = nil
            if relaunches { ApplicationRelaunch.relaunch() }
            if succeeded { scope?.features.toasts.present(.importSucceeded, at: .window) }
        }
        DialogSheet.present(on: window, onDismiss: ended) { [app] dismiss in
            BrowserImportView(
                imports: app.features.imports, engine: app.engine, window: scope.id.rawValue,
                currentSpace: { [weak scope] in scope?.selection.shownSpace.rawValue },
                dismiss: dismiss,
                succeed: {
                    succeeded = true
                    dismiss()
                },
                relaunch: {
                    relaunches = true
                    dismiss()
                }
            ) { [weak scope] id in
                scope?.features.commandBar.close()
                scope?.library.exit()
                scope?.switching.selectSpace(SpaceID(id))
            }
        }
    }

    func openHelp(_ url: URL) {
        guard let scope = windows.frontRegular ?? windows.openRegular() else { return }
        scope.bringToFront()
        scope.opening.newTab(url)
    }

    func openSettings(_ page: ChromiumSettings, in profile: ProfileID) {
        if page != .settings { settings.close() }
        guard let space = app.firstSpace(of: profile) else { return }
        let regular = windows.front.filter { $0.kind == .regular }
        let found = regular.first { $0.shownProfile == profile } ?? regular.first
        guard let scope = found ?? windows.openRegular(WindowRequest(space: space)) else { return }
        if scope.shownProfile != profile { scope.switching.selectSpace(space) }
        scope.bringToFront()
        scope.opening.newTab(page.url)
    }

    func createProfile() {
        guard let scope = windows.front.first else { return }
        scope.bringToFront()
        scope.spaces.askNewProfile(selecting: false)
    }
}

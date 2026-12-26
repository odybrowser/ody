import AppKit
import OdyApplication
import Sparkle

extension SoftwareUpdaterClient {
    @MainActor
    static func live() -> SoftwareUpdaterClient {
        guard Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") != nil else { return .disabled }
        let (actions, continuation) = AsyncStream.makeStream(of: DelegateAction.self)
        let manager = SoftwareUpdateManager(continuation: continuation)
        return SoftwareUpdaterClient(
            isDisabled: { false }, delegate: { actions },
            setupScheduledUpdateCheck: { manager.setupScheduledUpdateCheck() },
            checkForUpdates: { manager.checkForUpdates() },
            downloadUpdate: { manager.downloadUpdate() },
            installAndQuit: { manager.installAndQuit() },
            applicationWasAskedToQuit: { manager.applicationWasAskedToQuit() })
    }
}

@MainActor
private final class SoftwareUpdateManager: NSObject, SPUUpdaterDelegate {
    private let continuation: AsyncStream<SoftwareUpdaterClient.DelegateAction>.Continuation
    private let customUserDriver = CustomUserDriver()
    private lazy var updater = SPUUpdater(
        hostBundle: .main, applicationBundle: .main, userDriver: customUserDriver, delegate: self)
    private var installAndQuitHandler: (() -> Void)?
    private var quitFallback: Timer?
    private var canCheckForUpdates: NSKeyValueObservation?

    init(continuation: AsyncStream<SoftwareUpdaterClient.DelegateAction>.Continuation) {
        self.continuation = continuation
        super.init()
        customUserDriver.manager = self
    }

    func setupScheduledUpdateCheck() {
        do { try updater.start() } catch { NSLog("Ody: the updater did not start: \(error)") }
        canCheckForUpdates = updater.observe(\.canCheckForUpdates, options: [.initial, .new]) {
            [continuation] _, change in
            continuation.yield(.canCheckForUpdates(change.newValue ?? false))
        }
    }

    func checkForUpdates() { updater.checkForUpdates() }

    func downloadUpdate() {
        customUserDriver.acceptsNextUpdateFound = updater.canCheckForUpdates
        updater.checkForUpdates()
    }

    func didShowUpdate() { continuation.yield(.didShowUpdate) }

    func didFindUpdate(_ item: SUAppcastItem) { continuation.yield(.didFindUpdate(AppUpdate(item))) }

    func installAndQuit() -> Bool {
        guard let installAndQuitHandler else { return false }
        installAndQuitHandler()
        return true
    }

    func didDownloadUpdate(_ item: SUAppcastItem, installAndQuit: @escaping () -> Void) {
        installAndQuitHandler = installAndQuit
        continuation.yield(.didDownloadUpdate(AppUpdate(item)))
    }

    func willInstallAndRelaunch() {
        quitFallback?.invalidate()
        let timer = Timer(timeInterval: 1, repeats: false) { _ in NSRunningApplication.current.terminate() }
        RunLoop.main.add(timer, forMode: .common)
        quitFallback = timer
    }

    func applicationWasAskedToQuit() {
        quitFallback?.invalidate()
        quitFallback = nil
    }

    func updater(
        _ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem,
        immediateInstallationBlock immediateInstallHandler: @escaping () -> Void
    ) -> Bool {
        didDownloadUpdate(item) { [weak self] in
            immediateInstallHandler()
            self?.willInstallAndRelaunch()
        }
        return true
    }

    func updaterDidNotFindUpdate(_ updater: SPUUpdater, error: any Error) {
        continuation.yield(.didNotFindUpdate)
    }

    func updater(_ updater: SPUUpdater, didAbortWithError error: any Error) {
        installAndQuitHandler = nil
        continuation.yield(.didAbort)
    }
}

extension AppUpdate {
    fileprivate init(_ item: SUAppcastItem) {
        self.init(
            title: item.title ?? "", bundleVersion: item.versionString,
            displayVersionString: item.displayVersionString)
    }
}

@MainActor
private final class CustomUserDriver: NSObject, SPUUserDriver {
    weak var manager: SoftwareUpdateManager?
    private var checkingStatusController: UpdaterStatusController?
    private var newVersionController: UpdaterWindowController?
    private var downloadingStatusController: UpdaterStatusController?
    private var expectedContentLength: UInt64 = 0
    private var receivedContentLength: UInt64 = 0
    var acceptsNextUpdateFound = false
    private var foundItem: SUAppcastItem?

    func show(_ request: SPUUpdatePermissionRequest, reply: @escaping (SUUpdatePermissionResponse) -> Void) {
        reply(SUUpdatePermissionResponse(automaticUpdateChecks: true, sendSystemProfile: false))
    }

    func showUserInitiatedUpdateCheck(cancellation: @escaping () -> Void) {
        checkingStatusController = statusController("Checking for updates...", onClose: cancellation)
    }

    func showUpdateInFocus() {
        for controller in [checkingStatusController, newVersionController, downloadingStatusController] {
            controller?.window?.makeKeyAndOrderFront(nil)
        }
    }

    func showUpdateFound(
        with appcastItem: SUAppcastItem, state: SPUUserUpdateState, reply: @escaping (SPUUserUpdateChoice) -> Void
    ) {
        closeCheckingStatus()
        guard state.userInitiated else {
            guard state.stage == .downloaded, let manager else { return reply(.dismiss) }
            var reply = Optional(reply)
            return manager.didDownloadUpdate(appcastItem) {
                reply?(.install)
                reply = nil
            }
        }
        foundItem = appcastItem
        manager?.didShowUpdate()
        let answer = { [weak self] (accepted: Bool) in
            guard let self else { return }
            newVersionController = nil
            if accepted { downloadingStatusController = statusController("", onClose: nil, shown: false) }
            reply(accepted ? .install : .dismiss)
            if accepted, state.stage == .installing { manager?.willInstallAndRelaunch() }
            if !accepted { manager?.didFindUpdate(appcastItem) }
        }
        if acceptsNextUpdateFound {
            acceptsNextUpdateFound = false
            return answer(true)
        }
        let primaryButtonTitle = state.stage == .notDownloaded ? "Download" : "Install and Relaunch"
        newVersionController = UpdaterWindowController(
            displayStyle: .hasUpdate(AppUpdate(appcastItem), primaryButtonTitle: primaryButtonTitle), completion: answer
        )
    }

    func showUpdateReleaseNotes(with downloadData: SPUDownloadData) {}
    func showUpdateReleaseNotesFailedToDownloadWithError(_ error: any Error) {}

    func showUpdateNotFoundWithError(_ error: any Error, acknowledgement: @escaping () -> Void) {
        closeCheckingStatus()
        newVersionController = UpdaterWindowController(displayStyle: .upToDate) { [weak self] _ in
            self?.newVersionController = nil
            acknowledgement()
        }
    }

    func showUpdaterError(_ error: any Error, acknowledgement: @escaping () -> Void) {
        closeCheckingStatus()
        if let foundItem { manager?.didFindUpdate(foundItem) }
        let alert = NSAlert()
        alert.messageText = "Update error!"
        alert.informativeText = error.localizedDescription
        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: "Download manually")
        if alert.runModal() == .alertSecondButtonReturn, let url = URL(string: "https://odybrowser.com") {
            NSWorkspace.shared.open(url)
        }
        acknowledgement()
    }

    func showDownloadInitiated(cancellation: @escaping () -> Void) {
        expectedContentLength = 0
        receivedContentLength = 0
        downloadingStatusController?.onClose = { [weak self] in
            let item = self?.foundItem
            cancellation()
            if let item { self?.manager?.didFindUpdate(item) }
        }
        downloadingStatusController?.present()
    }

    func showDownloadDidReceiveExpectedContentLength(_ expectedContentLength: UInt64) {
        self.expectedContentLength = expectedContentLength
    }

    func showDownloadDidReceiveData(ofLength length: UInt64) {
        receivedContentLength += length
        let total = max(expectedContentLength, receivedContentLength)
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.zeroPadsFractionDigits = true
        downloadingStatusController?.progress = (Double(receivedContentLength), Double(total))
        downloadingStatusController?.statusTextFieldText =
            "\(formatter.string(fromByteCount: Int64(receivedContentLength))) of "
            + formatter.string(fromByteCount: Int64(total))
    }

    func showDownloadDidStartExtractingUpdate() {
        downloadingStatusController?.onClose = nil
        downloadingStatusController?.buttonEnabled = false
        downloadingStatusController?.statusTextFieldText = "Preparing…"
        downloadingStatusController?.progress = nil
        downloadingStatusController?.present()
    }

    func showExtractionReceivedProgress(_ progress: Double) {
        downloadingStatusController?.progress = (progress, 1)
    }

    func showReady(toInstallAndRelaunch reply: @escaping (SPUUserUpdateChoice) -> Void) {
        let install = { [weak self] in
            reply(.install)
            self?.manager?.willInstallAndRelaunch()
        }
        guard let controller = downloadingStatusController else { return install() }
        controller.statusTextFieldText = "Ready to Install"
        controller.progress = (1, 1)
        controller.buttonEnabled = true
        controller.onClose = { [weak self] in
            let item = self?.foundItem
            reply(.dismiss)
            guard let item, let manager = self?.manager else { return }
            manager.didDownloadUpdate(item) { [weak manager] in manager?.downloadUpdate() }
        }
        controller.setButton("Install and Relaunch") { [weak controller] in
            controller?.onClose = nil
            install()
        }
        controller.present()
        NSApp.requestUserAttention(.informationalRequest)
    }

    func showInstallingUpdate(
        withApplicationTerminated applicationTerminated: Bool, retryTerminatingApplication: @escaping () -> Void
    ) {
        downloadingStatusController?.onClose = nil
        downloadingStatusController?.statusTextFieldText = "Installing update... "
        downloadingStatusController?.progress = nil
        downloadingStatusController?.buttonEnabled = false
        downloadingStatusController?.present()
    }

    func showUpdateInstalledAndRelaunched(_ relaunched: Bool, acknowledgement: @escaping () -> Void) {
        acknowledgement()
    }

    func dismissUpdateInstallation() {
        acceptsNextUpdateFound = false
        foundItem = nil
        closeCheckingStatus()
        downloadingStatusController?.onClose = nil
        downloadingStatusController?.close()
        downloadingStatusController = nil
        newVersionController?.dismiss()
        newVersionController = nil
    }

    private func closeCheckingStatus() {
        checkingStatusController?.onClose = nil
        checkingStatusController?.close()
        checkingStatusController = nil
    }

    private func statusController(_ text: String, onClose: (() -> Void)?, shown: Bool = true)
        -> UpdaterStatusController
    {
        let controller = UpdaterStatusController(statusTextFieldText: text)
        controller.setButton("Cancel") { [weak controller] in controller?.close() }
        controller.onClose = onClose
        if shown { controller.present() }
        return controller
    }
}

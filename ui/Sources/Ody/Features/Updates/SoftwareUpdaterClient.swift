import Foundation

package struct SoftwareUpdaterClient: Sendable {
    package typealias DelegateAction = UpdaterEvent

    package var isDisabled: @Sendable () -> Bool
    package var delegate: @Sendable () -> AsyncStream<DelegateAction>
    package var setupScheduledUpdateCheck: @MainActor @Sendable () -> Void
    package var checkForUpdates: @MainActor @Sendable () -> Void
    package var downloadUpdate: @MainActor @Sendable () -> Void
    package var installAndQuit: @MainActor @Sendable () async -> Bool
    package var applicationWasAskedToQuit: @MainActor @Sendable () -> Void

    package init(
        isDisabled: @escaping @Sendable () -> Bool, delegate: @escaping @Sendable () -> AsyncStream<DelegateAction>,
        setupScheduledUpdateCheck: @escaping @MainActor @Sendable () -> Void,
        checkForUpdates: @escaping @MainActor @Sendable () -> Void,
        downloadUpdate: @escaping @MainActor @Sendable () -> Void,
        installAndQuit: @escaping @MainActor @Sendable () async -> Bool,
        applicationWasAskedToQuit: @escaping @MainActor @Sendable () -> Void
    ) {
        self.isDisabled = isDisabled
        self.delegate = delegate
        self.setupScheduledUpdateCheck = setupScheduledUpdateCheck
        self.checkForUpdates = checkForUpdates
        self.downloadUpdate = downloadUpdate
        self.installAndQuit = installAndQuit
        self.applicationWasAskedToQuit = applicationWasAskedToQuit
    }

    package static let disabled = SoftwareUpdaterClient(
        isDisabled: { true }, delegate: { AsyncStream { $0.finish() } }, setupScheduledUpdateCheck: {},
        checkForUpdates: {}, downloadUpdate: {}, installAndQuit: { false }, applicationWasAskedToQuit: {})
}

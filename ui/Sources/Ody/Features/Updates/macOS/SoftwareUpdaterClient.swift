import Foundation
import OdyApplication

struct SoftwareUpdaterClient: Sendable {
    typealias DelegateAction = UpdaterEvent

    var isDisabled: @Sendable () -> Bool
    var delegate: @Sendable () -> AsyncStream<DelegateAction>
    var setupScheduledUpdateCheck: @MainActor @Sendable () -> Void
    var checkForUpdates: @MainActor @Sendable () -> Void
    var downloadUpdate: @MainActor @Sendable () -> Void
    var installAndQuit: @MainActor @Sendable () async -> Bool
    var applicationWasAskedToQuit: @MainActor @Sendable () -> Void

    static let disabled = SoftwareUpdaterClient(
        isDisabled: { true }, delegate: { AsyncStream { $0.finish() } }, setupScheduledUpdateCheck: {},
        checkForUpdates: {}, downloadUpdate: {}, installAndQuit: { false }, applicationWasAskedToQuit: {})
}

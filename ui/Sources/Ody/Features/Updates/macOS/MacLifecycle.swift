import AppKit
import OdyApplication

@MainActor
final class MacLifecycle {
    enum Event { case computerSleeping, screenSleeping, screensaverActive, screenLocked }

    private var began: [Event: Date] = [:]
    private let inactiveLengthSatisfiedForAutoUpdate: () -> Void

    init(inactiveLengthSatisfiedForAutoUpdate: @escaping () -> Void) {
        self.inactiveLengthSatisfiedForAutoUpdate = inactiveLengthSatisfiedForAutoUpdate
        let workspace = NSWorkspace.shared.notificationCenter
        let distributed = DistributedNotificationCenter.default()
        observe(workspace, NSWorkspace.willSleepNotification, NSWorkspace.didWakeNotification, .computerSleeping)
        observe(
            workspace, NSWorkspace.screensDidSleepNotification, NSWorkspace.screensDidWakeNotification,
            .screenSleeping)
        observe(
            distributed, .init("com.apple.screensaver.didstart"), .init("com.apple.screensaver.didstop"),
            .screensaverActive)
        observe(distributed, .init("com.apple.screenIsLocked"), .init("com.apple.screenIsUnlocked"), .screenLocked)
    }

    private func observe(
        _ center: NotificationCenter, _ begin: Notification.Name, _ end: Notification.Name, _ event: Event
    ) {
        center.addObserver(forName: begin, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.began[event] = .now }
        }
        center.addObserver(forName: end, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.ended(event) }
        }
    }

    private func ended(_ event: Event) {
        guard let start = began.removeValue(forKey: event),
            UpdateRelaunchPolicy.wasAwayLongEnough(from: start, to: .now)
        else { return }
        inactiveLengthSatisfiedForAutoUpdate()
    }
}

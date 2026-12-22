import AppKit

/// Arc's `MacLifecycle`: the times the user is away from the Mac. As Arc's older rule, which an install held in
/// December 2026: when one that lasted longer than the delay ends, the app may restart into a staged update.
@MainActor
final class MacLifecycle {
    enum Event { case computerSleeping, screenSleeping, screensaverActive, screenLocked }

    /// Arc's `auto-update-inactivity-delay-in-seconds`, a remote value, as that install held it.
    static let inactivityDelay: TimeInterval = 120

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
            Date.now.timeIntervalSince(start) > Self.inactivityDelay
        else { return }
        inactiveLengthSatisfiedForAutoUpdate()
    }
}

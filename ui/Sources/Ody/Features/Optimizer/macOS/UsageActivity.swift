import AppKit

@MainActor
final class UsageActivity {
    private enum Pause { case computerSleeping, screenSleeping, screensaverActive, screenLocked, sessionInactive }

    var changed: (Bool) -> Void = { _ in }
    private(set) var isInUse = false
    private var pauses: Set<Pause> = []

    init() {
        let workspace = NSWorkspace.shared.notificationCenter
        let distributed = DistributedNotificationCenter.default()
        observe(workspace, NSWorkspace.willSleepNotification, NSWorkspace.didWakeNotification, .computerSleeping)
        observe(
            workspace, NSWorkspace.screensDidSleepNotification, NSWorkspace.screensDidWakeNotification,
            .screenSleeping)
        observe(
            workspace, NSWorkspace.sessionDidResignActiveNotification,
            NSWorkspace.sessionDidBecomeActiveNotification, .sessionInactive)
        observe(
            distributed, .init("com.apple.screensaver.didstart"), .init("com.apple.screensaver.didstop"),
            .screensaverActive)
        observe(distributed, .init("com.apple.screenIsLocked"), .init("com.apple.screenIsUnlocked"), .screenLocked)
        for name in [
            NSApplication.didBecomeActiveNotification, NSApplication.didResignActiveNotification,
            NSApplication.didHideNotification, NSApplication.didUnhideNotification,
            NSApplication.didChangeOcclusionStateNotification,
        ] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.update() }
            }
        }
        update()
    }

    private func observe(
        _ center: NotificationCenter, _ begin: Notification.Name, _ end: Notification.Name, _ pause: Pause
    ) {
        center.addObserver(forName: begin, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.pauses.insert(pause)
                self?.update()
            }
        }
        center.addObserver(forName: end, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.pauses.remove(pause)
                self?.update()
            }
        }
    }

    private func update() {
        let app = NSApplication.shared
        let inUse = pauses.isEmpty && app.isActive && !app.isHidden && app.occlusionState.contains(.visible)
        guard inUse != isInUse else { return }
        isInUse = inUse
        changed(inUse)
    }
}

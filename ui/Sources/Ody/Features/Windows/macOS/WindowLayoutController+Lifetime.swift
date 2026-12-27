import AppKit
import Observation

extension WindowLayoutController {
    func follow<Value>(_ value: () -> Value, then again: @escaping @MainActor (WindowLayoutController) -> Void) -> Value
    {
        withObservationTracking(value) { [weak self] in
            Task { @MainActor in
                guard let self, !self.hasEnded else { return }
                again(self)
            }
        }
    }

    func startObserving() {
        guard !isObserving else { return }
        isObserving = true
        observeModel()
        observeSpaceStyleEditor()
        observeWindowAppearance()
    }

    func stopTrackingWindow() {
        peekSwipe.cancel()
        dismissSidebarPreview()
        toolTipController.tearDown()
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
        appAppearance = nil
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
    }

    func end() {
        guard !hasEnded else { return }
        hasEnded = true
        stopTrackingWindow()
        for task in [hoverRelease, revealingCurrentTab, sidebarPreviewExit] { task?.cancel() }
        for ticker in [pullTicker, fadeTicker, dockTicker] { ticker.stop() }
        let content = hosting
        hosting = nil
        Task { @MainActor in content?.removeFromSuperview() }
    }
}

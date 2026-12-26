import AppKit
import ODK
import OdyApplication
import OdyDomain

@MainActor
final class FocusRouter {
    let arbiter = FocusArbiter()
    var page: (PageID) -> (any Page)? = { _ in nil }
    private weak var keptResponder: NSResponder?

    init() {
        arbiter.apply = { [weak self] id in self?.page(id)?.activate() }
        arbiter.isHosted = { [weak self] id in self?.page(id).map { $0.view.window != nil } ?? true }
    }

    @discardableResult
    func request(_ reason: FocusReason, page: PageID? = nil) -> FocusOutcome {
        let outcome = arbiter.request(reason, page: page)
        if outcome == .waiting {
            DispatchQueue.main.async { [arbiter] in arbiter.flush() }
        }
        return outcome
    }

    func windowClosed() {
        arbiter.cancel(windowClosed: true)
        keptResponder = nil
    }

    func keepResponder(of window: NSWindow) {
        keptResponder = window.firstResponder
    }

    func restoreResponder(in window: NSWindow?, eligible: Bool) {
        defer { keptResponder = nil }
        guard eligible, let window, let responder = keptResponder else { return }
        if let view = responder as? NSView, view.window !== window { return }
        window.makeFirstResponder(responder)
    }
}

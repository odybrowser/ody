import AppKit
import OdyApplication

final class PageHostContainer: NSView {
    private(set) weak var hosted: NSView?
    private(set) var claim: HostClaim?
    private var request: PageHostRequest?
    private weak var ledger: PageHostLedger?
    var isWanted: () -> Bool = { true }
    var attached: () -> Void = {}

    override var isFlipped: Bool { true }

    func show(_ view: NSView, as request: PageHostRequest?, in ledger: PageHostLedger?) {
        let replaced = hosted !== view
        if replaced {
            release()
            subviews.forEach { $0.removeFromSuperview() }
            hosted = view
        }
        self.request = request
        self.ledger = ledger
        if request != nil { settle() } else if replaced { attach() }
    }

    func release() {
        guard let claim else { return }
        self.claim = nil
        ledger?.relinquish(claim)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        let held = hosted?.superview === self
        settle()
        if held, window != nil, isAuthorized { attached() }
    }

    override func resizeSubviews(withOldSize oldSize: NSSize) { fit() }

    func fit() {
        guard !bounds.isEmpty else { return }
        subviews.forEach { $0.frame = bounds }
    }

    private func settle() {
        guard let request else { return }
        guard hosted != nil, window != nil, isWanted() else { return release() }
        if claim == nil, let ledger { claim = ledger.claim(request) { [weak self] in self?.settle() } }
        attach()
    }

    private func attach() {
        guard let hosted, isAuthorized else { return }
        guard hosted.superview !== self else { return fit() }
        hosted.removeFromSuperview()
        hosted.translatesAutoresizingMaskIntoConstraints = true
        addSubview(hosted)
        fit()
        if window != nil { attached() }
    }

    private var isAuthorized: Bool {
        guard request != nil else { return true }
        return claim.map { ledger?.isCurrent($0) == true } ?? false
    }
}

import AppKit
import ODK
import Observation
import OdyCapture
import OdyDomain
import OdyIdentity

@MainActor
final class RegionCapture {
    private var running: UUID?
    private weak var selection: RegionSelectionView?

    var hasResult: Bool { selection?.hasResult == true }

    func cancel() {
        running = nil
        selection?.finish()
        selection = nil
    }

    func windowResignedKey() {
        if selection?.hasResult != true { cancel() }
    }

    func begin(on page: any Page, in capture: CaptureController) {
        cancel()
        let session = CaptureSession(page: PageID(page.id), address: page.url)
        running = session.id
        page.snapshot { [weak self, weak capture, weak page] snapshot in
            guard let self, let capture, let host = capture.host, let page, let window = page.view.window,
                window.isKeyWindow, isCurrent(session, on: page, for: host)
            else { return }
            guard let bitmap = snapshot?.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
                host.show(.failed, on: page.id)
                return
            }
            let colors = OdyToolTipPalette.forWindow(window)
            let view = RegionSelectionView(image: bitmap, frame: page.view.bounds, palette: colors) {
                [weak self, weak capture, weak page] result, view in
                guard let capture, let host = capture.host, let page, host.frontPage?.id == page.id,
                    page.url == session.address
                else {
                    view.finish()
                    return
                }
                let menu = CaptureActionMenu(result: result, capture: capture, source: session.address, pageID: page.id)
                {
                    [weak self, weak capture, weak page] in
                    if let self, let capture, let page { self.begin(on: page, in: capture) }
                } edit: { [weak view, weak capture] in
                    if let view, let capture, let host = capture.host {
                        view.edit(
                            result, palette: host.theme.primaryColorPalette, capture: capture,
                            source: session.address)
                    }
                }
                view.show(menu)
            }
            selection = view
            page.view.addSubview(view, positioned: .above, relativeTo: nil)
            view.takeFocus(in: window)
            withObservationTracking {
                _ = page.url
                _ = host.frontPage?.id
            } onChange: { [weak self] in
                Task { @MainActor in if self?.running == session.id { self?.cancel() } }
            }
        }
    }

    private func isCurrent(_ session: CaptureSession, on page: any Page, for host: any CaptureHost) -> Bool {
        session.isCurrent(running: running, frontPage: host.frontPage.map { PageID($0.id) }, address: page.url)
    }
}

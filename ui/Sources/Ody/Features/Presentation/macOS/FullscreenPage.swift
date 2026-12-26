import AppKit
import ODK
import OdyApplication
import OdyDomain
import SwiftUI

@MainActor
final class FullscreenPage {
    let page: any Page
    private let ledger: PageHostLedger
    private var claim: HostClaim?
    private let surface = NSView()
    private var hint: NSHostingView<FullscreenExitHint>?
    private var hintTimer: Task<Void, Never>?
    private var origin: String?

    init?(page: any Page, in content: NSView, origin: String, window: WindowID, ledger: PageHostLedger) {
        guard page.view.superview is PageHostContainer else { return nil }
        self.page = page
        self.ledger = ledger
        claim = ledger.claim(PageHostRequest(page: PageID(page.id), window: window))
        surface.frame = content.bounds
        surface.autoresizingMask = [.width, .height]
        content.addSubview(surface)
        surface.addSubview(page.view)
        page.view.autoresizingMask = [.width, .height]
        page.view.frame = surface.bounds
        page.activate()
        showHint(for: origin)
    }

    func showHint(for origin: String) {
        guard self.origin != origin else { return }
        self.origin = origin
        hintTimer?.cancel()
        hint?.removeFromSuperview()
        let hint = NSHostingView(rootView: FullscreenExitHint(origin: origin))
        self.hint = hint
        hint.translatesAutoresizingMaskIntoConstraints = false
        surface.addSubview(hint)
        NSLayoutConstraint.activate([
            hint.topAnchor.constraint(equalTo: surface.safeAreaLayoutGuide.topAnchor, constant: 20),
            hint.centerXAnchor.constraint(equalTo: surface.centerXAnchor),
            hint.widthAnchor.constraint(lessThanOrEqualTo: surface.widthAnchor, constant: -40),
        ])
        hintTimer = Task { [weak hint] in
            do { try await Task.sleep(for: .seconds(4)) } catch { return }
            hint?.removeFromSuperview()
        }
    }

    func dismiss(refocus: Bool) {
        hintTimer?.cancel()
        let release = claim.map(ledger.relinquish)
        claim = nil
        if release == .restored, refocus, page.view.superview !== surface { page.activate() }
        surface.removeFromSuperview()
    }
}

private struct FullscreenExitHint: View {
    let origin: String

    var body: some View {
        Text("\(origin) · Press Esc to exit full screen")
            .lineLimit(1)
            .truncationMode(.middle)
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(.black.opacity(0.85), in: Capsule())
            .allowsHitTesting(false)
    }
}

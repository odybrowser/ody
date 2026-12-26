import AppKit

@MainActor
final class DisplayLinkTicker: NSObject {
    private var link: CADisplayLink?
    private var tick: () -> Void = {}

    func start(in window: NSWindow, tick: @escaping () -> Void) {
        self.tick = tick
        guard link == nil else { return }
        run(window.displayLink(target: self, selector: #selector(fire)))
    }

    func start(on screen: NSScreen, tick: @escaping () -> Void) {
        stop()
        self.tick = tick
        run(screen.displayLink(target: self, selector: #selector(fire)))
    }

    func stop() {
        link?.invalidate()
        link = nil
    }

    private func run(_ link: CADisplayLink) {
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    @objc private func fire() { tick() }
}

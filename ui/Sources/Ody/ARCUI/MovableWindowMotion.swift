import AppKit
import simd

/// How ARCUI's `MovableWindow` follows a drag, settles and opens, as read from Arc 1.178.2. The springs' responses are
/// the ones measured in Arc: half of what its code asks for, since its display link runs two frames ahead.
@MainActor
final class MovableWindowMotion {
    private static let throwSpeed: CGFloat = 350

    private let window: NSWindow
    private let ticker = DisplayLinkTicker()
    private var spring: FrameSpring?
    private var drag: Drag?

    private struct Drag {
        let grabbed: NSPoint
        var size: NSSize
        var samples: [(time: TimeInterval, point: NSPoint)] = []
    }

    init(window: NSWindow) { self.window = window }

    /// The window's frame, or the one it is on its way to.
    var restingFrame: NSRect { spring?.target ?? window.frame }

    var position: WindowPosition {
        let frame = restingFrame
        for (index, screen) in NSScreen.screens.enumerated() {
            for corner in WindowPosition.Corner.allCases {
                let resting = screen.frame(at: corner, size: frame.size)
                if abs(resting.minX - frame.minX) < 1, abs(resting.minY - frame.minY) < 1 {
                    return .screen(corner, frame.size, index)
                }
            }
        }
        return .absolute(frame)
    }

    /// Grows a window with a frame of its own from 85 %, and slides one in a corner in from the side, or from above or
    /// below where another screen is beside it.
    func open(at position: WindowPosition, frame: NSRect) {
        guard case .screen(let corner, _, _) = position, let screen = NSScreen.holding(frame) else {
            window.setFrame(frame.insetBy(dx: frame.width * 0.075, dy: frame.height * 0.075), display: true)
            window.orderFrontRegardless()
            return move(to: frame, response: 0.325)
        }
        var start = frame.offsetBy(dx: (corner.isLeft ? -1 : 1) * (frame.width + 10), dy: 0)
        if NSScreen.screens.contains(where: { $0.visibleFrame.minX < start.midX && start.midX < $0.visibleFrame.maxX })
        {
            start.origin = NSPoint(
                x: frame.minX, y: corner.isTop ? screen.frame.maxY : screen.frame.minY - frame.height)
        }
        window.setFrame(start, display: true)
        window.orderFrontRegardless()
        move(to: frame, response: 0.425)
    }

    func place(at frame: NSRect) {
        drag?.size = frame.size
        if spring != nil { spring?.target = frame } else { window.setFrame(frame, display: true) }
    }

    /// Past the screens' edges the window moves 65 % of the way. A drag catches it on its way somewhere.
    func dragMoved() {
        guard window.isVisible else { return }
        let point = NSEvent.mouseLocation
        let time = CACurrentMediaTime()
        var drag =
            self.drag
            ?? Drag(
                grabbed: NSPoint(x: point.x - window.frame.minX, y: point.y - window.frame.minY),
                size: restingFrame.size)
        stop()
        drag.samples.removeAll { time - $0.time > 0.05 }
        drag.samples.append((time, point))
        self.drag = drag
        let frame = NSRect(
            origin: NSPoint(x: point.x - drag.grabbed.x, y: point.y - drag.grabbed.y), size: window.frame.size)
        let screens = NSScreen.screens.map(\.visibleFrame).reduce(NSRect.null) { $0.union($1) }
        let inside = frame.moved(inside: screens.insetBy(dx: 10, dy: 10))
        window.setFrameOrigin(
            NSPoint(
                x: inside.minX + (frame.minX - inside.minX) * 0.65, y: inside.minY + (frame.minY - inside.minY) * 0.65))
    }

    func dragEnded() {
        guard let drag else { return }
        self.drag = nil
        let point = NSEvent.mouseLocation
        let time = CACurrentMediaTime()
        var velocity = CGVector.zero
        if let first = drag.samples.first(where: { time - $0.time <= 0.05 }) {
            velocity.dx = (point.x - first.point.x) / (time - first.time)
            velocity.dy = (point.y - first.point.y) / (time - first.time)
        }
        let isThrow =
            hypot(velocity.dx, velocity.dy) > Self.throwSpeed
            && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        settle(size: drag.size, velocity: isThrow ? velocity : nil)
    }

    /// Into the corner it was thrown to, or inside its screen's edges. Arc keeps the throw's speed with no corner to
    /// go to as well, and its springs' clock, twice as fast as it asks for, doubles that speed.
    func settle(size: NSSize? = nil, velocity: CGVector? = nil) {
        var frame = NSRect(origin: window.frame.origin, size: size ?? window.frame.size)
        guard let screen = window.screen ?? .holding(frame) else { return }
        window.contentMaxSize = screen.largestMovableWindow(like: frame.size)
        if frame.width > window.contentMaxSize.width { frame.size = window.contentMaxSize }
        let corner = velocity.flatMap {
            WindowPosition.Corner.thrown($0, from: NSEvent.mouseLocation, in: screen.frame)
        }
        let target =
            corner.map { screen.frame(at: $0, size: frame.size) } ?? frame.moved(inside: screen.movableWindowBounds)
        guard target != window.frame || velocity != nil else { return }
        let speed = velocity ?? .zero
        move(to: target, velocity: CGVector(dx: speed.dx * 2, dy: speed.dy * 2), response: 0.45)
    }

    func stop() {
        ticker.stop()
        spring = nil
        drag = nil
    }

    private func move(to target: NSRect, velocity: CGVector = .zero, response: Double) {
        guard let screen = NSScreen.holding(target) else { return window.setFrame(target, display: true) }
        spring = FrameSpring(from: window.frame, to: target, velocity: velocity, response: response)
        var last = CACurrentMediaTime()
        ticker.start(on: screen) { [weak self] in
            guard let self, var spring else { return }
            let now = CACurrentMediaTime()
            let frame = spring.advance(by: now - last)
            last = now
            self.spring = spring.isSettled ? nil : spring
            window.setFrame(frame, display: true)
            if spring.isSettled { ticker.stop() }
        }
    }
}

/// A spring with a damping ratio of 0.9 over a frame's origin and size.
private struct FrameSpring {
    var target: NSRect
    private var value: SIMD4<Double>
    private var velocity: SIMD4<Double>
    private let frequency: Double

    init(from frame: NSRect, to target: NSRect, velocity: CGVector, response: Double) {
        self.target = target
        value = SIMD4(frame.minX, frame.minY, frame.width, frame.height)
        self.velocity = SIMD4(velocity.dx, velocity.dy, 0, 0)
        frequency = 2 * .pi / response
    }

    private var end: SIMD4<Double> { SIMD4(target.minX, target.minY, target.width, target.height) }
    var isSettled: Bool { simd_reduce_max(simd_abs(value - end)) < 0.2 && simd_reduce_max(simd_abs(velocity)) < 10 }

    mutating func advance(by time: TimeInterval) -> NSRect {
        let decay = 0.9 * frequency
        let turn = frequency * (1 - 0.9 * 0.9).squareRoot()
        let (fade, sine, cosine) = (exp(-decay * time), sin(turn * time), cos(turn * time))
        let offset = value - end
        value = end + fade * (offset * cosine + (velocity + decay * offset) / turn * sine)
        velocity = fade * (velocity * cosine - (decay * velocity + frequency * frequency * offset) / turn * sine)
        return isSettled ? target : NSRect(x: value[0], y: value[1], width: value[2], height: value[3])
    }
}

import AppKit

/// ARCUI's `WindowPosition`, in the JSON its Codable writes: a corner of a screen with the window's size and the
/// screen's index, or a frame of its own.
enum WindowPosition: Codable {
    case screen(Corner, CGSize?, Int?)
    case absolute(CGRect)

    enum Corner: Codable, CaseIterable {
        case topLeft, topRight, bottomLeft, bottomRight

        var isLeft: Bool { self == .topLeft || self == .bottomLeft }
        var isTop: Bool { self == .topLeft || self == .topRight }

        /// Arc's choice for a throw: the corner whose direction from the pointer is closest to the throw's, within 45°.
        /// Neither the speed nor the distance counts.
        static func thrown(_ velocity: CGVector, from point: NSPoint, in frame: NSRect) -> Corner? {
            let angles = allCases.map { corner in
                let x = (corner.isLeft ? frame.minX : frame.maxX) - point.x
                let y = (corner.isTop ? frame.maxY : frame.minY) - point.y
                return (corner, abs(atan2(velocity.dx * y - velocity.dy * x, velocity.dx * x + velocity.dy * y)))
            }
            return angles.min { $0.1 < $1.1 }.flatMap { $0.1 < .pi / 4 ? $0.0 : nil }
        }
    }
}

extension NSScreen {
    /// Where a movable window may rest: 10 pt inside the menu bar, the Dock and the screen's edges.
    var movableWindowBounds: NSRect { visibleFrame.insetBy(dx: 10, dy: 10) }

    static func holding(_ frame: NSRect) -> NSScreen? {
        func overlap(_ screen: NSScreen) -> CGFloat {
            let shared = screen.frame.intersection(frame)
            return shared.width * shared.height
        }
        return screens.max { overlap($0) < overlap($1) }.flatMap { overlap($0) > 0 ? $0 : nil } ?? main
    }

    /// Arc's largest movable window: 61.7 % of the screen's width, and no taller than its bounds.
    func largestMovableWindow(like size: NSSize) -> NSSize {
        let scale = min(frame.width * 0.617 / size.width, movableWindowBounds.height / size.height)
        return NSSize(width: size.width * scale, height: size.height * scale)
    }

    func frame(at corner: WindowPosition.Corner, size: NSSize) -> NSRect {
        let bounds = movableWindowBounds
        return NSRect(
            x: corner.isLeft ? bounds.minX : bounds.maxX - size.width,
            y: corner.isTop ? bounds.maxY - size.height : bounds.minY, width: size.width, height: size.height)
    }
}

extension NSRect {
    func moved(inside bounds: NSRect) -> NSRect {
        var frame = self
        frame.origin.x = max(bounds.minX, min(minX, bounds.maxX - width))
        frame.origin.y = max(bounds.minY, min(minY, bounds.maxY - height))
        return frame
    }
}

import CoreGraphics
import Foundation

extension CGRect {
    package func corner(_ index: Int) -> CGPoint {
        CGPoint(x: index == 0 || index == 3 ? minX : maxX, y: index < 2 ? minY : maxY)
    }
}

extension CaptureMark {
    package enum Handle: Hashable, Sendable { case corner(Int), point(Int) }

    package var bounds: CGRect {
        (kind == .arrow ? spine : points).reduce(CGRect.null) { $0.union(CGRect(origin: $1, size: .zero)) }
    }

    package var handles: [(handle: Handle, at: CGPoint)] {
        if kind == .arrow || kind == .line { return points.indices.map { (.point($0), points[$0]) } }
        let bounds = bounds
        return (0..<4).map { (.corner($0), bounds.corner($0)) }
    }

    package static let gripSpread: CGFloat = 28

    package func grips(spread: CGFloat, in image: CGSize) -> [(handle: Handle, at: CGPoint)] {
        guard kind == .counter else { return handles }
        let bounds = bounds
        var wide = bounds.insetBy(dx: min(0, (bounds.width - spread) / 2), dy: min(0, (bounds.height - spread) / 2))
        wide.origin.x += max(0, -wide.minX) + min(0, image.width - wide.maxX)
        wide.origin.y += max(0, -wide.minY) + min(0, image.height - wide.maxY)
        return (0..<4).map { (.corner($0), wide.corner($0)) }
    }

    package func grip(
        at point: CGPoint, radius: CGFloat, spread: CGFloat, in image: CGSize
    ) -> (handle: Handle, pull: CGSize)? {
        if kind == .counter, bounds.width < spread, contains(point, tolerance: 0) { return nil }
        return zip(grips(spread: spread, in: image), handles).map { grip, handle in
            (
                handle.handle, CGSize(width: handle.at.x - point.x, height: handle.at.y - point.y),
                hypot(grip.at.x - point.x, grip.at.y - point.y)
            )
        }
        .filter { $0.2 <= radius }.min { $0.2 < $1.2 }.map { ($0.0, $0.1) }
    }

    package var isEmpty: Bool {
        switch kind {
        case .rectangle, .ellipse, .redact, .spotlight: bounds.width < 1 || bounds.height < 1
        default: false
        }
    }

    package func moved(by delta: CGSize, in image: CGSize) -> CaptureMark {
        let bounds = bounds
        let dx = min(max(delta.width, -bounds.minX), max(-bounds.minX, image.width - bounds.maxX))
        let dy = min(max(delta.height, -bounds.minY), max(-bounds.minY, image.height - bounds.maxY))
        var next = self
        next.points = points.map { CGPoint(x: $0.x + dx, y: $0.y + dy) }
        return next
    }

    package func resized(
        _ handle: Handle, to point: CGPoint, constrained: Bool, in image: CGSize,
        measure: (String, CaptureMarkStyle) -> CGSize
    ) -> CaptureMark {
        var next = self
        switch handle {
        case .point(let index):
            guard points.indices.contains(index) else { return self }
            func inside(_ point: CGPoint) -> CGPoint {
                CGPoint(x: min(image.width, max(0, point.x)), y: min(image.height, max(0, point.y)))
            }
            guard index < 2, points.count > 1 else {
                next.points[index] = inside(point)
                return next
            }
            let target = inside(constrained ? Self.snapped(point, around: points[1 - index]) : point)
            if points.count > 2 {
                next.points[2] = inside(
                    CGPoint(
                        x: points[2].x + (target.x - points[index].x) / 2,
                        y: points[2].y + (target.y - points[index].y) / 2))
            }
            next.points[index] = target
        case .corner(let corner):
            let bounds = bounds
            let anchor = bounds.corner((corner + 2) % 4)
            let grabbed = bounds.corner(corner)
            let reach = CGSize(width: point.x - anchor.x, height: point.y - anchor.y)
            let side = CGSize(
                width: reach.width == 0 ? grabbed.x - anchor.x : reach.width,
                height: reach.height == 0 ? grabbed.y - anchor.y : reach.height)
            let room = CGSize(
                width: side.width < 0 ? anchor.x : image.width - anchor.x,
                height: side.height < 0 ? anchor.y : image.height - anchor.y)
            func placed(_ wanted: CGSize, fitting: Bool = true) -> [CGPoint] {
                let fit =
                    fitting && wanted.width > 0 && wanted.height > 0
                    ? min(1, room.width / wanted.width, room.height / wanted.height) : 1
                let size = CGSize(width: wanted.width * fit, height: wanted.height * fit)
                let end = CGPoint(
                    x: anchor.x + (side.width < 0 ? -size.width : size.width),
                    y: anchor.y + (side.height < 0 ? -size.height : size.height))
                return [
                    CGPoint(x: min(anchor.x, end.x), y: min(anchor.y, end.y)),
                    CGPoint(
                        x: max(anchor.x, end.x), y: max(anchor.y, end.y)),
                ]
            }
            switch kind {
            case .rectangle, .ellipse, .redact, .spotlight:
                let edge = max(abs(reach.width), abs(reach.height))
                next.points = constrained ? placed(CGSize(width: edge, height: edge)) : [anchor, point]
            case .image, .counter:
                guard bounds.width > 0, bounds.height > 0 else { return self }
                let factor = max(abs(reach.width) / bounds.width, abs(reach.height) / bounds.height, 8 / bounds.width)
                next.points = placed(CGSize(width: bounds.width * factor, height: bounds.height * factor))
                if kind == .counter { next.style.fontSize = next.bounds.width / CaptureMarkStyle.badgeRatio }
            case .text:
                guard bounds.height > 0 else { return self }
                next.style.fontSize = max(4, style.fontSize * abs(reach.height) / bounds.height)
                var size = Self.textSize(text, next.style, measure)
                for _ in 0..<3 where size.width > room.width && room.width > 0 {
                    next.style.fontSize = max(4, next.style.fontSize * room.width / size.width)
                    size = Self.textSize(text, next.style, measure)
                }
                next.points = placed(size, fitting: false)
            case .pen, .highlighter:
                var x = grabbed.x == anchor.x ? 1 : reach.width / (grabbed.x - anchor.x)
                var y = grabbed.y == anchor.y ? 1 : reach.height / (grabbed.y - anchor.y)
                if constrained {
                    var size = max(abs(x), abs(y))
                    if bounds.width > 0 { size = min(size, room.width / bounds.width) }
                    if bounds.height > 0 { size = min(size, room.height / bounds.height) }
                    x = x < 0 ? -size : size
                    y = y < 0 ? -size : size
                }
                next.points = points.map {
                    CGPoint(x: anchor.x + ($0.x - anchor.x) * x, y: anchor.y + ($0.y - anchor.y) * y)
                }
            case .arrow, .line: break
            }
        }
        return next
    }

    package static func textSize(
        _ text: String, _ style: CaptureMarkStyle, _ measure: (String, CaptureMarkStyle) -> CGSize
    ) -> CGSize {
        let size = measure(text, style)
        return CGSize(width: max(style.fontSize * 0.66, size.width.rounded(.up)), height: size.height.rounded(.up))
    }

    package static func badge(at center: CGPoint, fontSize: CGFloat) -> [CGPoint] {
        let half = fontSize * CaptureMarkStyle.badgeRatio / 2
        return [CGPoint(x: center.x - half, y: center.y - half), CGPoint(x: center.x + half, y: center.y + half)]
    }

    package static func snapped(_ point: CGPoint, around origin: CGPoint) -> CGPoint {
        let length = hypot(point.x - origin.x, point.y - origin.y)
        let step = CGFloat.pi / 4
        let angle = (atan2(point.y - origin.y, point.x - origin.x) / step).rounded() * step
        return CGPoint(x: origin.x + cos(angle) * length, y: origin.y + sin(angle) * length)
    }
}

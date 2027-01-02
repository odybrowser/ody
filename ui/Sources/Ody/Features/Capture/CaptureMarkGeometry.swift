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
        points.reduce(CGRect.null) { $0.union(CGRect(origin: $1, size: .zero)) }
    }

    package var handles: [(handle: Handle, at: CGPoint)] {
        if kind == .arrow { return points.indices.map { (.point($0), points[$0]) } }
        let bounds = bounds
        return (0..<4).map { (.corner($0), bounds.corner($0)) }
    }

    package func handle(at point: CGPoint, radius: CGFloat) -> Handle? {
        handles.map { ($0.handle, hypot($0.at.x - point.x, $0.at.y - point.y)) }
            .filter { $0.1 <= radius }.min { $0.1 < $1.1 }?.0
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
        measure: (String, CGFloat) -> CGSize
    ) -> CaptureMark {
        var next = self
        switch handle {
        case .point(let index):
            guard points.indices.contains(index) else { return self }
            let target = constrained ? Self.snapped(point, around: points[points.count - 1 - index]) : point
            next.points[index] = CGPoint(
                x: min(image.width, max(0, target.x)), y: min(image.height, max(0, target.y)))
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
            case .image:
                guard bounds.width > 0, bounds.height > 0 else { return self }
                let factor = max(abs(reach.width) / bounds.width, abs(reach.height) / bounds.height, 8 / bounds.width)
                next.points = placed(CGSize(width: bounds.width * factor, height: bounds.height * factor))
            case .text:
                guard bounds.height > 0 else { return self }
                next.style.fontSize = max(4, style.fontSize * abs(reach.height) / bounds.height)
                var size = Self.textSize(text, next.style.fontSize, measure)
                for _ in 0..<3 where size.width > room.width && room.width > 0 {
                    next.style.fontSize = max(4, next.style.fontSize * room.width / size.width)
                    size = Self.textSize(text, next.style.fontSize, measure)
                }
                next.points = placed(size, fitting: false)
            case .pen:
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
            case .arrow: break
            }
        }
        return next
    }

    package static func textSize(_ text: String, _ fontSize: CGFloat, _ measure: (String, CGFloat) -> CGSize) -> CGSize
    {
        let size = measure(text, fontSize)
        return CGSize(width: max(fontSize * 0.66, size.width.rounded(.up)), height: size.height.rounded(.up))
    }

    package static func snapped(_ point: CGPoint, around origin: CGPoint) -> CGPoint {
        let length = hypot(point.x - origin.x, point.y - origin.y)
        let step = CGFloat.pi / 4
        let angle = (atan2(point.y - origin.y, point.x - origin.x) / step).rounded() * step
        return CGPoint(x: origin.x + cos(angle) * length, y: origin.y + sin(angle) * length)
    }
}

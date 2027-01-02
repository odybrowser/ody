import Foundation

extension CaptureMark {
    package var isCurved: Bool { kind == .arrow && style.arrow == .curved && points.count > 2 }

    package var control: CGPoint {
        guard isCurved else { return points.first ?? .zero }
        return CGPoint(
            x: 2 * points[2].x - (points[0].x + points[1].x) / 2, y: 2 * points[2].y - (points[0].y + points[1].y) / 2)
    }

    package var barbs: [[CGPoint]] {
        guard kind == .arrow, style.arrow != .tapered, points.count > 1 else { return [] }
        let start = points[0]
        let end = points[1]
        let head = min(style.width * 6, hypot(end.x - start.x, end.y - start.y) * 0.45)
        func pair(at tip: CGPoint, from tail: CGPoint) -> [[CGPoint]] {
            let angle = atan2(tip.y - tail.y, tip.x - tail.x)
            return [-CGFloat.pi / 6, .pi / 6].map { offset in
                [tip, CGPoint(x: tip.x - cos(angle + offset) * head, y: tip.y - sin(angle + offset) * head)]
            }
        }
        switch style.arrow {
        case .double: return pair(at: end, from: start) + pair(at: start, from: end)
        case .curved where isCurved && control != end: return pair(at: end, from: control)
        default: return pair(at: end, from: start)
        }
    }

    package var taper: [CGPoint] {
        guard kind == .arrow, style.arrow == .tapered, points.count > 1 else { return [] }
        let start = points[0]
        let end = points[1]
        let length = hypot(end.x - start.x, end.y - start.y)
        guard length > 0 else { return [] }
        let along = CGPoint(x: (end.x - start.x) / length, y: (end.y - start.y) / length)
        let reach = min(max(style.width * 5, 10), length * 0.5)
        let neck = CGPoint(x: end.x - along.x * reach, y: end.y - along.y * reach)
        func side(_ half: CGFloat) -> CGPoint {
            CGPoint(x: neck.x - along.y * half, y: neck.y + along.x * half)
        }
        return [
            start, side(style.width * 0.75), side(reach * 0.55), end, side(-reach * 0.55), side(-style.width * 0.75),
        ]
    }

    package func bent(in image: CGSize) -> CaptureMark {
        guard kind == .arrow, points.count > 1 else { return self }
        var next = self
        next.points = Array(points.prefix(2))
        guard style.arrow == .curved else { return next }
        guard points.count < 3 else { return self }
        let along = CGSize(width: points[1].x - points[0].x, height: points[1].y - points[0].y)
        next.points.append(
            CGPoint(
                x: min(image.width, max(0, (points[0].x + points[1].x) / 2 + along.height * 0.2)),
                y: min(image.height, max(0, (points[0].y + points[1].y) / 2 - along.width * 0.2))))
        return next
    }
}

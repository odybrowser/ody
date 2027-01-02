import Foundation

extension CaptureMark {
    package var strokeWidth: CGFloat { kind == .highlighter ? style.width * 4 : style.width }

    package var isCurved: Bool { kind == .arrow && style.arrow == .curved && points.count > 2 }

    package var control: CGPoint {
        guard isCurved else { return points.first ?? .zero }
        return CGPoint(
            x: 2 * points[2].x - (points[0].x + points[1].x) / 2, y: 2 * points[2].y - (points[0].y + points[1].y) / 2)
    }

    package var spine: [CGPoint] {
        guard kind == .arrow else { return points }
        guard isCurved else { return Array(points.prefix(2)) }
        let control = control
        return (0...16).map { step in
            let t = CGFloat(step) / 16
            let a = (1 - t) * (1 - t)
            let b = 2 * t * (1 - t)
            return CGPoint(
                x: a * points[0].x + b * control.x + t * t * points[1].x,
                y: a * points[0].y + b * control.y + t * t * points[1].y)
        }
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

    package func simplified(tolerance: CGFloat) -> CaptureMark {
        var next = self
        next.points = Self.simplify(points[...], tolerance)
        return next
    }

    private static func simplify(_ points: ArraySlice<CGPoint>, _ tolerance: CGFloat) -> [CGPoint] {
        guard points.count > 2, let first = points.first, let last = points.last else { return Array(points) }
        var far = (index: points.startIndex, distance: CGFloat(0))
        for index in points.indices.dropFirst().dropLast() {
            let distance = distance(from: points[index], to: first, last)
            if distance > far.distance { far = (index, distance) }
        }
        guard far.distance > tolerance else { return [first, last] }
        return simplify(points[...far.index], tolerance).dropLast() + simplify(points[far.index...], tolerance)
    }

    static func distance(from point: CGPoint, to start: CGPoint, _ end: CGPoint) -> CGFloat {
        let dx = end.x - start.x
        let dy = end.y - start.y
        let length = dx * dx + dy * dy
        let along = length == 0 ? 0 : min(1, max(0, ((point.x - start.x) * dx + (point.y - start.y) * dy) / length))
        return hypot(point.x - start.x - along * dx, point.y - start.y - along * dy)
    }
}

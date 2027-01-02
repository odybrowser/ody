import Foundation

extension CaptureMark {
    package struct Turn: Sendable {
        package let entry: CGPoint
        package let corner: CGPoint
        package let exit: CGPoint
    }

    package var strokeWidth: CGFloat { kind == .highlighter ? style.width * 4 : style.width }

    package var turns: [Turn] {
        guard kind == .pen || kind == .highlighter, points.count > 2 else { return [] }
        return (1..<points.count - 1).map { index in
            let corner = points[index]
            let before = CGSize(width: points[index - 1].x - corner.x, height: points[index - 1].y - corner.y)
            let after = CGSize(width: points[index + 1].x - corner.x, height: points[index + 1].y - corner.y)
            let near = hypot(before.width, before.height)
            let far = hypot(after.width, after.height)
            guard near > 0, far > 0 else { return Turn(entry: corner, corner: corner, exit: corner) }
            let cosine = (before.width * after.width + before.height * after.height) / (near * far)
            let half = (max(0, 1 + cosine) / 2).squareRoot()
            let reach = min(near / 2, far / 2, half > 0.0001 ? strokeWidth / 2 / half : .infinity)
            return Turn(
                entry: CGPoint(
                    x: corner.x + before.width / near * reach, y: corner.y + before.height / near * reach),
                corner: corner,
                exit: CGPoint(x: corner.x + after.width / far * reach, y: corner.y + after.height / far * reach))
        }
    }

    package var spine: [CGPoint] {
        switch kind {
        case .arrow:
            guard isCurved else { return Array(points.prefix(2)) }
            return Self.curve(from: points[0], through: control, to: points[1], steps: 16)
        case .pen, .highlighter:
            guard let first = points.first, let last = points.last, points.count > 2 else { return points }
            return [first] + turns.flatMap { Self.curve(from: $0.entry, through: $0.corner, to: $0.exit, steps: 4) }
                + [last]
        default: return points
        }
    }

    package func simplified(tolerance: CGFloat) -> CaptureMark {
        var next = self
        next.points = Self.simplify(points[...], tolerance)
        return next
    }

    private static func curve(from start: CGPoint, through control: CGPoint, to end: CGPoint, steps: Int) -> [CGPoint] {
        (0...steps).map { step in
            let t = CGFloat(step) / CGFloat(steps)
            let a = (1 - t) * (1 - t)
            let b = 2 * t * (1 - t)
            return CGPoint(
                x: a * start.x + b * control.x + t * t * end.x, y: a * start.y + b * control.y + t * t * end.y)
        }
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

    static func distance(from point: CGPoint, to path: [CGPoint]) -> CGFloat {
        guard let first = path.first else { return .infinity }
        return zip(path, path.dropFirst()).map { distance(from: point, to: $0, $1) }.min()
            ?? hypot(point.x - first.x, point.y - first.y)
    }
}

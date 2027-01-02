import Foundation

extension CaptureMark {
    package func contains(_ point: CGPoint, tolerance: CGFloat) -> Bool {
        let bounds = bounds
        switch kind {
        case .image, .text, .redact:
            return bounds.insetBy(dx: -tolerance, dy: -tolerance).contains(point)
        case .rectangle:
            let reach = (style.isFilled ? 0 : style.width / 2) + tolerance
            guard bounds.insetBy(dx: -reach, dy: -reach).contains(point) else { return false }
            return style.isFilled || !Self.inset(bounds, by: reach).contains(point)
        case .ellipse:
            let reach = style.width / 2 + tolerance
            return Self.ellipse(bounds.insetBy(dx: -reach, dy: -reach), contains: point)
                && !Self.ellipse(Self.inset(bounds, by: reach), contains: point)
        case .spotlight:
            let outer = bounds.insetBy(dx: -tolerance, dy: -tolerance)
            return style.shape == .ellipse ? Self.ellipse(outer, contains: point) : outer.contains(point)
        case .arrow, .pen:
            let reach = style.width / 2 + tolerance
            return zip(points, points.dropFirst()).contains { Self.distance(from: point, to: $0, $1) <= reach }
        }
    }

    private static func inset(_ rect: CGRect, by reach: CGFloat) -> CGRect {
        rect.width > reach * 2 && rect.height > reach * 2 ? rect.insetBy(dx: reach, dy: reach) : .null
    }

    private static func ellipse(_ rect: CGRect, contains point: CGPoint) -> Bool {
        guard !rect.isNull, rect.width > 0, rect.height > 0 else { return false }
        let x = (point.x - rect.midX) / (rect.width / 2)
        let y = (point.y - rect.midY) / (rect.height / 2)
        return x * x + y * y <= 1
    }

    private static func distance(from point: CGPoint, to start: CGPoint, _ end: CGPoint) -> CGFloat {
        let dx = end.x - start.x
        let dy = end.y - start.y
        let length = dx * dx + dy * dy
        let along = length == 0 ? 0 : min(1, max(0, ((point.x - start.x) * dx + (point.y - start.y) * dy) / length))
        return hypot(point.x - start.x - along * dx, point.y - start.y - along * dy)
    }
}

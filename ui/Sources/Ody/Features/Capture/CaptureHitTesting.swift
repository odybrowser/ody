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
        case .counter:
            let outer = bounds.insetBy(dx: -tolerance, dy: -tolerance)
            return style.badge == .square ? outer.contains(point) : Self.ellipse(outer, contains: point)
        case .arrow where style.arrow == .tapered:
            let taper = taper
            guard let first = taper.first else { return false }
            return Self.polygon(taper, contains: point)
                || Self.distance(from: point, to: taper + [first]) <= tolerance
        case .line, .arrow, .pen, .highlighter:
            let reach = strokeWidth / 2 + tolerance
            return Self.distance(from: point, to: spine) <= reach
                || barbs.contains { Self.distance(from: point, to: $0) <= reach }
        }
    }

    private static func polygon(_ corners: [CGPoint], contains point: CGPoint) -> Bool {
        var inside = false
        var previous = corners[corners.count - 1]
        for corner in corners {
            if (corner.y > point.y) != (previous.y > point.y),
                point.x < (previous.x - corner.x) * (point.y - corner.y) / (previous.y - corner.y) + corner.x
            {
                inside.toggle()
            }
            previous = corner
        }
        return inside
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
}

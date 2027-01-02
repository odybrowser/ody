import CoreGraphics
import OdyCapture

extension CaptureMark {
    var outline: CGPath {
        let bounds = bounds
        switch kind {
        case .ellipse: return CGPath(ellipseIn: bounds, transform: nil)
        case .spotlight:
            let radius = min(16, bounds.width / 2, bounds.height / 2)
            switch style.shape {
            case .rectangle: return CGPath(rect: bounds, transform: nil)
            case .rounded:
                return CGPath(roundedRect: bounds, cornerWidth: radius, cornerHeight: radius, transform: nil)
            case .ellipse: return CGPath(ellipseIn: bounds, transform: nil)
            }
        case .counter:
            let radius = style.badge == .square ? bounds.width * 0.26 : bounds.width / 2
            return CGPath(roundedRect: bounds, cornerWidth: radius, cornerHeight: radius, transform: nil)
        case .line:
            let path = CGMutablePath()
            path.addLines(between: points)
            return path
        case .arrow: return arrow
        case .pen, .highlighter: return stroke
        default: return CGPath(rect: bounds, transform: nil)
        }
    }

    private var stroke: CGPath {
        let path = CGMutablePath()
        guard let start = points.first, let end = points.last else { return path }
        path.move(to: start)
        if bounds.size == .zero {
            path.addLine(to: CGPoint(x: start.x + strokeWidth / 100, y: start.y))
        } else if points.count > 2 {
            for index in 1..<points.count - 1 {
                let next = points[index + 1]
                path.addQuadCurve(
                    to: CGPoint(x: (points[index].x + next.x) / 2, y: (points[index].y + next.y) / 2),
                    control: points[index])
            }
            path.addLine(to: end)
        } else {
            path.addLine(to: end)
        }
        return path
    }

    private var arrow: CGPath {
        let path = CGMutablePath()
        guard points.count > 1 else { return path }
        let start = points[0]
        let end = points[1]
        let length = hypot(end.x - start.x, end.y - start.y)
        let head = min(style.width * 6, length * 0.45)
        func barbs(at tip: CGPoint, from tail: CGPoint) {
            let angle = atan2(tip.y - tail.y, tip.x - tail.x)
            for offset in [-CGFloat.pi / 6, .pi / 6] {
                path.move(to: tip)
                path.addLine(
                    to: CGPoint(x: tip.x - cos(angle + offset) * head, y: tip.y - sin(angle + offset) * head))
            }
        }
        switch style.arrow {
        case .standard, .double:
            path.addLines(between: [start, end])
            barbs(at: end, from: start)
            if style.arrow == .double { barbs(at: start, from: end) }
        case .curved:
            guard isCurved else {
                path.addLines(between: [start, end])
                barbs(at: end, from: start)
                return path
            }
            let control = control
            path.move(to: start)
            path.addQuadCurve(to: end, control: control)
            barbs(at: end, from: control == end ? start : control)
        case .tapered:
            guard length > 0 else { return path }
            let along = CGPoint(x: (end.x - start.x) / length, y: (end.y - start.y) / length)
            let across = CGPoint(x: -along.y, y: along.x)
            let reach = min(max(style.width * 5, 10), length * 0.5)
            let neck = CGPoint(x: end.x - along.x * reach, y: end.y - along.y * reach)
            func side(_ half: CGFloat) -> CGPoint {
                CGPoint(x: neck.x + across.x * half, y: neck.y + across.y * half)
            }
            path.addLines(
                between: [
                    start, side(style.width * 0.75), side(reach * 0.55), end, side(-reach * 0.55),
                    side(-style.width * 0.75),
                ])
            path.closeSubpath()
        }
        return path
    }
}

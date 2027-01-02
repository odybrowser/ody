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
            return path
        }
        for turn in turns {
            path.addLine(to: turn.entry)
            path.addQuadCurve(to: turn.exit, control: turn.corner)
        }
        path.addLine(to: end)
        return path
    }

    private var arrow: CGPath {
        let path = CGMutablePath()
        guard points.count > 1 else { return path }
        if style.arrow == .tapered {
            path.addLines(between: taper)
            path.closeSubpath()
            return path
        }
        path.move(to: points[0])
        if isCurved { path.addQuadCurve(to: points[1], control: control) } else { path.addLine(to: points[1]) }
        for barb in barbs { path.addLines(between: barb) }
        return path
    }
}

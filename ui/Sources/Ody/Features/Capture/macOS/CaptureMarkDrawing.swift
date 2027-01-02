import AppKit
import OdyCapture
import SwiftUI

extension CaptureColor {
    private var components: (red: CGFloat, green: CGFloat, blue: CGFloat) {
        (CGFloat((rgb >> 16) & 255) / 255, CGFloat((rgb >> 8) & 255) / 255, CGFloat(rgb & 255) / 255)
    }

    var cgColor: CGColor {
        CGColor(srgbRed: components.red, green: components.green, blue: components.blue, alpha: 1)
    }

    var color: Color { Color(.sRGB, red: components.red, green: components.green, blue: components.blue) }
}

extension CaptureMark {
    static func font(_ size: CGFloat) -> NSFont { .systemFont(ofSize: size, weight: .semibold) }

    static func measure(_ text: String, _ size: CGFloat) -> CGSize {
        (text as NSString).size(withAttributes: [.font: font(size)])
    }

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
        case .arrow:
            let path = CGMutablePath()
            guard let start = points.first, let end = points.last else { return path }
            let angle = atan2(end.y - start.y, end.x - start.x)
            let head = min(style.width * 6, hypot(end.x - start.x, end.y - start.y) * 0.45)
            path.addLines(between: [start, end])
            for offset in [-CGFloat.pi / 6, .pi / 6] {
                path.move(to: end)
                path.addLine(
                    to: CGPoint(x: end.x - cos(angle + offset) * head, y: end.y - sin(angle + offset) * head))
            }
            return path
        case .pen:
            let path = CGMutablePath()
            path.addLines(between: points)
            if let start = points.first, bounds.size == .zero {
                path.addLine(to: CGPoint(x: start.x + style.width / 100, y: start.y))
            }
            return path
        default: return CGPath(rect: bounds, transform: nil)
        }
    }

    var tracesStroke: Bool { kind == .arrow || kind == .pen }

    func draw(in context: CGContext) {
        switch kind {
        case .image, .redact, .spotlight: break
        case .rectangle where style.isFilled:
            context.setFillColor(style.color.cgColor.copy(alpha: style.opacity) ?? style.color.cgColor)
            context.fill(bounds)
        case .text:
            let graphics = NSGraphicsContext(cgContext: context, flipped: true)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = graphics
            (text as NSString).draw(
                at: bounds.origin,
                withAttributes: [
                    .font: Self.font(style.fontSize),
                    .foregroundColor: NSColor(cgColor: style.color.cgColor) ?? .black,
                ])
            NSGraphicsContext.restoreGraphicsState()
        default:
            context.addPath(outline)
            context.setStrokeColor(style.color.cgColor)
            context.setLineWidth(style.width)
            context.setLineCap(.round)
            context.setLineJoin(.round)
            context.strokePath()
        }
    }
}

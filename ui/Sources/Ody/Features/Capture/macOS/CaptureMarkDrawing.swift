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
    var ink: CGColor { CGColor(gray: takesLightInk ? 1 : 0, alpha: 1) }
}

extension CaptureMark {
    var tracesStroke: Bool {
        switch kind {
        case .line, .pen, .highlighter: true
        case .arrow: style.arrow != .tapered
        default: false
        }
    }

    func draw(in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        let color = style.color.cgColor
        switch kind {
        case .image, .redact, .spotlight: break
        case .rectangle where style.isFilled:
            context.setFillColor(color.copy(alpha: style.opacity) ?? color)
            context.fill(bounds)
        case .arrow where style.arrow == .tapered:
            context.addPath(outline)
            context.setFillColor(color)
            context.fillPath()
        case .text: drawText(in: context)
        case .counter: drawBadge(in: context)
        default:
            if kind == .highlighter {
                context.setBlendMode(.multiply)
                context.setAlpha(style.opacity)
            }
            context.addPath(outline)
            context.setStrokeColor(color)
            context.setLineWidth(strokeWidth)
            context.setLineCap(kind == .highlighter ? .butt : .round)
            context.setLineJoin(.round)
            context.strokePath()
        }
    }
}

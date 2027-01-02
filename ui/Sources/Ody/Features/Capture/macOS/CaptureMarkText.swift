import AppKit
import OdyCapture

extension CaptureMark {
    static func font(_ style: CaptureMarkStyle) -> NSFont {
        let base = NSFont.systemFont(ofSize: style.fontSize, weight: .semibold)
        let design: NSFontDescriptor.SystemDesign? =
            switch style.text {
            case .rounded, .roundedBoxed: .rounded
            case .monospaced, .monospacedBoxed: .monospaced
            default: nil
            }
        guard let design, let descriptor = base.fontDescriptor.withDesign(design) else { return base }
        return NSFont(descriptor: descriptor, size: style.fontSize) ?? base
    }

    static func padding(_ style: CaptureMarkStyle) -> CGSize {
        style.text.isBoxed ? CGSize(width: style.fontSize * 0.4, height: style.fontSize * 0.16) : .zero
    }

    static func measure(_ text: String, _ style: CaptureMarkStyle) -> CGSize {
        let size = (text as NSString).size(withAttributes: [.font: font(style)])
        let padding = padding(style)
        return CGSize(width: size.width + padding.width * 2, height: size.height + padding.height * 2)
    }

    private func write(
        _ text: String, at point: CGPoint, _ attributes: [NSAttributedString.Key: Any], in context: CGContext
    ) {
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        (text as NSString).draw(at: point, withAttributes: attributes)
        NSGraphicsContext.restoreGraphicsState()
    }

    func drawText(in context: CGContext) {
        let font = Self.font(style)
        let padding = Self.padding(style)
        let origin = CGPoint(x: bounds.minX + padding.width, y: bounds.minY + padding.height)
        var ink = style.color.cgColor
        if style.text.isBoxed {
            let radius = min(style.fontSize * 0.3, bounds.height / 2)
            context.addPath(CGPath(roundedRect: bounds, cornerWidth: radius, cornerHeight: radius, transform: nil))
            context.setFillColor(style.color.cgColor)
            context.fillPath()
            ink = style.color.ink
        }
        if style.text == .outlined {
            write(
                text, at: origin,
                [.font: font, .strokeColor: NSColor(cgColor: style.color.ink) ?? .white, .strokeWidth: 16], in: context)
        }
        write(text, at: origin, [.font: font, .foregroundColor: NSColor(cgColor: ink) ?? .black], in: context)
    }

    func drawBadge(in context: CGContext) {
        let bounds = bounds
        let color = style.color.cgColor
        let isOutlined = style.badge == .outline
        context.addPath(outline)
        context.setFillColor(isOutlined ? style.color.ink : color)
        context.fillPath()
        if isOutlined {
            let line = max(1, bounds.width * 0.08)
            let inner = bounds.insetBy(dx: line / 2, dy: line / 2)
            context.addPath(CGPath(ellipseIn: inner, transform: nil))
            context.setStrokeColor(color)
            context.setLineWidth(line)
            context.strokePath()
        }
        let label = "\(number)"
        var size = bounds.width / CaptureMarkStyle.badgeRatio
        func attributes() -> [NSAttributedString.Key: Any] {
            [
                .font: NSFont.monospacedDigitSystemFont(ofSize: size, weight: .bold),
                .foregroundColor: NSColor(cgColor: isOutlined ? color : style.color.ink) ?? .black,
            ]
        }
        var extent = (label as NSString).size(withAttributes: attributes())
        if extent.width > bounds.width * 0.8, extent.width > 0 {
            size *= bounds.width * 0.8 / extent.width
            extent = (label as NSString).size(withAttributes: attributes())
        }
        write(
            label, at: CGPoint(x: bounds.midX - extent.width / 2, y: bounds.midY - extent.height / 2), attributes(),
            in: context)
    }
}

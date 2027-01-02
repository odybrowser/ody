import AppKit
import OdyCapture

@MainActor
final class CaptureRenderer {
    let original: CGImage
    let size: CGSize
    private var patch: (document: CaptureDocument, hidden: UUID?, image: CGImage, frame: CGRect)?

    init(original: CGImage) {
        self.original = original
        size = CGSize(width: original.width, height: original.height)
    }

    func composite(_ document: CaptureDocument, assets: [UUID: CGImage]) -> CGImage? {
        if document.marks.isEmpty { return original }
        guard let context = Self.bitmap(CGRect(origin: .zero, size: size), like: original),
            draw(document, assets: assets, in: context, includingOriginal: true)
        else { return nil }
        return context.makeImage()
    }

    @discardableResult
    func draw(
        _ document: CaptureDocument, assets: [UUID: CGImage], hiding hidden: UUID? = nil, in context: CGContext,
        includingOriginal: Bool
    ) -> Bool {
        context.saveGState()
        defer { context.restoreGState() }
        let full = CGRect(origin: .zero, size: size)
        context.clip(to: full)
        drawLayers(document, assets: assets, hiding: hidden, in: context, includingOriginal: includingOriginal)
        let regions = document.marks(of: .redact).filter { $0.id != hidden }
            .map { $0.bounds.integral.intersection(full) }.filter { !$0.isEmpty }
        guard !regions.isEmpty else { return true }
        context.setShouldAntialias(false)
        context.clip(to: regions)
        context.setFillColor(gray: 0, alpha: 1)
        context.fill(full)
        guard document.effects.redaction != .blackOut else { return true }
        guard let patch = redaction(of: document, assets: assets, hiding: hidden, over: regions) else { return false }
        context.interpolationQuality = document.effects.redaction == .pixelate ? .none : .default
        Self.draw(patch.image, in: patch.frame, context)
        return true
    }

    private func drawLayers(
        _ document: CaptureDocument, assets: [UUID: CGImage], hiding hidden: UUID?, in context: CGContext,
        includingOriginal: Bool
    ) {
        let full = CGRect(origin: .zero, size: size)
        if includingOriginal { Self.draw(original, in: full, context) }
        let marks = document.ordered.filter { $0.id != hidden }
        for mark in marks where mark.kind == .image {
            guard let asset = mark.asset.flatMap({ assets[$0] }) else { continue }
            context.setAlpha(mark.style.opacity)
            Self.draw(asset, in: mark.bounds, context)
            context.setAlpha(1)
        }
        let windows = marks.filter { $0.kind == .spotlight }
        if !windows.isEmpty {
            context.addPath(windows.reduce(CGPath(rect: full, transform: nil)) { $0.subtracting($1.outline) })
            context.setFillColor(gray: 0, alpha: document.effects.backdrop)
            context.fillPath()
        }
        for mark in marks { mark.draw(in: context) }
    }

    private func redaction(
        of document: CaptureDocument, assets: [UUID: CGImage], hiding hidden: UUID?, over regions: [CGRect]
    ) -> (image: CGImage, frame: CGRect)? {
        if let patch, patch.document == document, patch.hidden == hidden { return (patch.image, patch.frame) }
        patch = nil
        let strength = document.effects.strength.rounded()
        let cover = regions.reduce(CGRect.null) { $0.union($1) }
        let full = CGRect(origin: .zero, size: size)
        let frame: CGRect
        if document.effects.redaction == .pixelate {
            let left = (cover.minX / strength).rounded(.down) * strength
            let top = (cover.minY / strength).rounded(.down) * strength
            frame = CGRect(
                x: left, y: top, width: (cover.maxX / strength).rounded(.up) * strength - left,
                height: (cover.maxY / strength).rounded(.up) * strength - top
            ).intersection(full)
        } else {
            frame = cover.insetBy(dx: -strength * 3, dy: -strength * 3).intersection(full)
        }
        guard let context = Self.bitmap(frame, like: original) else { return nil }
        drawLayers(document, assets: assets, hiding: hidden, in: context, includingOriginal: true)
        let image =
            document.effects.redaction == .pixelate
            ? CaptureRedaction.pixelated(context, block: Int(strength))
            : CaptureRedaction.blurred(context, radius: strength)
        guard let image else { return nil }
        patch = (document, hidden, image, frame)
        return (image, frame)
    }

    private static func bitmap(_ frame: CGRect, like image: CGImage) -> CGContext? {
        let space = image.colorSpace?.model == .rgb ? image.colorSpace : CGColorSpace(name: CGColorSpace.sRGB)
        guard let space, frame.width >= 1, frame.height >= 1,
            let context = CGContext(
                data: nil, width: Int(frame.width), height: Int(frame.height), bitsPerComponent: 8, bytesPerRow: 0,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        context.translateBy(x: 0, y: frame.height)
        context.scaleBy(x: 1, y: -1)
        context.translateBy(x: -frame.minX, y: -frame.minY)
        return context
    }

    private static func draw(_ image: CGImage, in rect: CGRect, _ context: CGContext) {
        context.saveGState()
        context.translateBy(x: rect.minX, y: rect.maxY)
        context.scaleBy(x: 1, y: -1)
        context.draw(image, in: CGRect(origin: .zero, size: rect.size))
        context.restoreGState()
    }
}

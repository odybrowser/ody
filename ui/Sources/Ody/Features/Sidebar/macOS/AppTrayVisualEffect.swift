import CoreImage
import SwiftUI

struct AppTrayVisualEffect: View {
    let favicon: NSImage
    let tileWidth: CGFloat

    var body: some View {
        let side = tileWidth / 5 * 16
        Color.clear
            .overlay {
                if let image = Self.image(for: favicon) {
                    Image(nsImage: image)
                        .resizable()
                        .frame(width: side, height: side)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private static let context = CIContext()
    private static let cache = NSCache<NSImage, NSImage>()

    static func image(for favicon: NSImage) -> NSImage? {
        if let image = cache.object(forKey: favicon) { return image }
        let pixels = 32
        guard
            let bitmap = CGContext(
                data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: bitmap, flipped: false)
        favicon.draw(in: NSRect(x: 0, y: 0, width: pixels, height: pixels))
        NSGraphicsContext.restoreGraphicsState()
        guard let source = bitmap.makeImage() else { return nil }
        let blurred = CIImage(cgImage: source).applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: 5])
        let output = blurred.applyingFilter(
            "CIColorControls",
            parameters: [
                kCIInputSaturationKey: 1.5, kCIInputBrightnessKey: 0.05, kCIInputContrastKey: 0.85,
            ])
        guard let filtered = context.createCGImage(output, from: output.extent) else { return nil }
        let image = NSImage(cgImage: filtered, size: NSSize(width: filtered.width, height: filtered.height))
        cache.setObject(image, forKey: favicon)
        return image
    }
}

struct AppTrayRing: View {
    let favicon: NSImage
    let tileWidth: CGFloat

    var body: some View {
        AppTrayVisualEffect(favicon: favicon, tileWidth: tileWidth)
            .mask { AppTrayRingShape().fill(style: FillStyle(eoFill: true)) }
    }
}

struct AppTrayRingShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = RoundedRectangle(cornerRadius: 12, style: .continuous).path(in: rect)
        path.addPath(RoundedRectangle(cornerRadius: 10, style: .continuous).path(in: rect.insetBy(dx: 2, dy: 2)))
        return path
    }
}

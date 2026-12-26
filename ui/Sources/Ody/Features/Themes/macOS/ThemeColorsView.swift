import ImageIO
import OdyDomain
import SwiftUI
import simd

struct ThemeColors: NSViewRepresentable, Equatable {
    let style: WindowTheme.Style
    let alpha: Double
    let underlay: ThemeColor
    let renderer: WindowSurface.Renderer

    func makeNSView(context: Context) -> Bitmap {
        let view = Bitmap()
        view.wantsLayer = true
        return view
    }

    func updateNSView(_ view: Bitmap, context: Context) {
        view.colors = self
        view.needsLayout = true
    }

    final class Bitmap: NSView {
        var colors: ThemeColors?
        private let gradient = CALayer()
        private var drawn: ThemeColors?

        override func layout() {
            super.layout()
            let size = bounds.size
            guard let colors, let layer, size.width > 0, size.height > 0 else { return }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            defer { CATransaction.commit() }
            if gradient.superlayer !== layer {
                layer.masksToBounds = true
                gradient.anchorPoint = .zero
                layer.addSublayer(gradient)
            }
            if drawn != colors {
                gradient.contents = Self.image(of: colors)
                drawn = colors
            }
            let skew = colors.renderer == .metal ? 1 : size.height / size.width
            let offset = size.height * skew
            gradient.bounds = CGRect(x: 0, y: 0, width: size.width + offset, height: size.height)
            gradient.position = CGPoint(x: layer.isGeometryFlipped ? 0 : -offset, y: 0)
            gradient.setAffineTransform(
                CGAffineTransform(a: 1, b: 0, c: layer.isGeometryFlipped ? -skew : skew, d: 1, tx: 0, ty: 0))
        }

        private static var recent: [(colors: ThemeColors, image: CGImage?)] = []

        private static func image(of colors: ThemeColors) -> CGImage? {
            if let cached = recent.first(where: { $0.colors == colors }) { return cached.image }
            let image = colors.image()
            recent = Array((recent + [(colors, image)]).suffix(8))
            return image
        }
    }

    private func image() -> CGImage? {
        let base: [ThemeColor]
        let overlay: [ThemeColor]
        switch style {
        case .color(.blendedGradient(let gradient)): (base, overlay) = (gradient.baseColors, gradient.overlayColors)
        case .color(.blendedSingleColor(let single)): (base, overlay) = ([single.color], [])
        case .color(.basicColor(let basic)): (base, overlay) = ([basic.color], [])
        }
        guard let first = base.first, let last = base.last else { return nil }
        let width = base.count > 1 ? 256 : 1
        let height = overlay.isEmpty ? 1 : 256
        let ends = (first.oklab, last.oklab)
        let over = overlay.first.flatMap { top in overlay.last.map { (top.alpha == 0 ? $0 : top, top.alpha, $0) } }
        var pixels = [Float](repeating: 0, count: width * height * 4)
        for row in 0..<height {
            let v = (Double(row) + 0.5) / Double(height)
            let above = over.map { ThemeColor.linear(oklab: $0.0.oklab + ($0.2.oklab - $0.0.oklab) * v) } ?? .zero
            let cover = over.map { ($0.1 + ($0.2.alpha - $0.1) * v) * alpha } ?? 0
            let rest = alpha * (1 - cover)
            for column in 0..<width {
                let along = (Double(column) + 0.5) / Double(width)
                let below = ThemeColor.linear(oklab: ends.0 + (ends.1 - ends.0) * min(along * 4 / 3, 1))
                let layer = ThemeColor(linear: (above * cover + below * rest) / max(cover + rest, .ulpOfOne))
                    .opacity(cover + rest).over(underlay)
                let color = ThemeColor.displayP3 * layer.linear
                for channel in 0..<3 {
                    pixels[(row * width + column) * 4 + channel] = Float(
                        ThemeColor.encoded(color[channel]) * layer.alpha)
                }
                pixels[(row * width + column) * 4 + 3] = Float(layer.alpha)
            }
        }
        return pixels.withUnsafeBytes { bytes in
            CGImage(
                width: width, height: height, bitsPerComponent: 32, bitsPerPixel: 128, bytesPerRow: width * 16,
                space: CGColorSpace(name: CGColorSpace.displayP3)!,
                bitmapInfo: CGBitmapInfo(
                    rawValue: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.floatComponents.rawValue
                        | CGBitmapInfo.byteOrder32Little.rawValue),
                provider: CGDataProvider(data: Data(bytes) as CFData)!, decode: nil, shouldInterpolate: true,
                intent: .defaultIntent)
        }
    }
}

extension ThemeColor {
    fileprivate static func decoded(_ value: Double) -> Double {
        let size = abs(value)
        return (value < 0 ? -1 : 1) * (size > 0.04045 ? pow((size + 0.055) / 1.055, 2.4) : size / 12.92)
    }

    fileprivate static func encoded(_ value: Double) -> Double {
        let size = abs(value)
        return (value < 0 ? -1 : 1) * (size > 0.0031308 ? 1.055 * pow(size, 1 / 2.4) - 0.055 : size * 12.92)
    }

    fileprivate var linear: SIMD3<Double> {
        SIMD3(Self.decoded(red), Self.decoded(green), Self.decoded(blue))
    }

    fileprivate init(linear: SIMD3<Double>) {
        self.init(red: Self.encoded(linear.x), green: Self.encoded(linear.y), blue: Self.encoded(linear.z))
    }

    fileprivate var oklab: SIMD3<Double> {
        let cone = Self.cones * linear
        return Self.opponents * SIMD3(cbrt(cone.x), cbrt(cone.y), cbrt(cone.z))
    }

    fileprivate static func linear(oklab: SIMD3<Double>) -> SIMD3<Double> {
        let cone = opponents.inverse * oklab
        return cones.inverse * (cone * cone * cone)
    }

    fileprivate static let displayP3 = simd_double3x3(rows: [
        SIMD3(0.8224621, 0.1775380, 0), SIMD3(0.0331941, 0.9668058, 0), SIMD3(0.0170827, 0.0723974, 0.9105199),
    ])
    private static let cones = simd_double3x3(rows: [
        SIMD3(0.4122214708, 0.5363325363, 0.0514459929), SIMD3(0.2119034982, 0.6806995451, 0.1073969566),
        SIMD3(0.0883024619, 0.2817188376, 0.6299787005),
    ])
    private static let opponents = simd_double3x3(rows: [
        SIMD3(0.2104542553, 0.7936177850, -0.0040720468), SIMD3(1.9779984951, -2.4285922050, 0.4505937099),
        SIMD3(0.0259040371, 0.7827717662, -0.8086757660),
    ])
}

@MainActor
enum WindowTexture {
    private static var images: [WindowTheme.Overlay: CGImage] = [:]

    static func image(_ overlay: WindowTheme.Overlay) -> CGImage {
        if let image = images[overlay] { return image }
        let name =
            switch overlay {
            case .grain: "grain"
            case .sand: "sand"
            case .denim: "denim"
            case .tweed: "tweed"
            }
        guard let url = Bundle.module.url(forResource: name, withExtension: "png", subdirectory: "ThemeTextures"),
            let source = CGImageSourceCreateWithURL(url as CFURL, nil),
            let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { preconditionFailure("Could not load window texture: \(name)") }
        images[overlay] = image
        return image
    }
}

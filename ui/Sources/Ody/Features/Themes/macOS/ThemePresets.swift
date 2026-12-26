import AppKit
import OdyApplication

extension SpaceStyleEditor {
    static let presetPages: [[ColorSet]] = {
        func srgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> EditorColor {
            EditorColor(NSColor(srgbRed: r, green: g, blue: b, alpha: 1))
        }
        func p3(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> EditorColor {
            EditorColor(NSColor(displayP3Red: r, green: g, blue: b, alpha: 1))
        }
        let linear = NSColorSpace(cgColorSpace: CGColorSpace(name: CGColorSpace.extendedLinearSRGB)!)!
        let brand = [
            srgb(0.950, 0.918, 0.894), srgb(0.950, 0.608, 0.733), srgb(0.651, 0.447, 0.616),
            srgb(0.949, 0.369, 0.420),
            EditorColor(NSColor(colorSpace: linear, components: [1, 0.235, 0.097, 1], count: 4)),
            p3(0.950, 0.840, 0.428), p3(0.451, 0.897, 0.612), p3(0.496, 0.721, 0.838), p3(0.401, 0.404, 0.527),
        ]
        let pastel = [
            p3(0.994, 0.984, 0.981), p3(0.985, 0.917, 0.951), p3(0.924, 0.825, 0.918), p3(0.968, 0.804, 0.822),
            p3(0.980, 0.882, 0.834), p3(0.996, 0.977, 0.906), p3(0.894, 0.988, 0.926), p3(0.880, 0.950, 0.984),
            p3(0.774, 0.776, 0.888),
        ]
        let drab = [
            p3(0.294, 0.231, 0.345), p3(0.384, 0.220, 0.337), p3(0.522, 0.267, 0.267), p3(0.655, 0.439, 0.282),
            p3(0.820, 0.706, 0.416), p3(0.804, 0.800, 0.659), p3(0.518, 0.659, 0.522), p3(0.204, 0.376, 0.294),
            p3(0.176, 0.267, 0.408),
        ]
        let greyscale = [1, 0.9, 0.8, 0.7, 0.5, 0.4, 0.2, 0.1, 0].map { p3($0, $0, $0) }
        return [
            brand.map { ColorSet(keyColor: $0) },
            brand.map { ColorSet(keyColor: $0, companions: 2, wheel: .analogous) },
            pastel.map { ColorSet(keyColor: $0) },
            drab.map { ColorSet(keyColor: $0) },
            greyscale.map { ColorSet(keyColor: $0) },
        ]
    }()
}

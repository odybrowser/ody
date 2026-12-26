import AppKit
import OdyApplication
import OdyDomain

struct AppKitThemeColors: ThemeColorConversion {
    func editorColor(_ color: ThemeColor) -> EditorColor { EditorColor(color.nsColor) }

    func themeColor(_ color: EditorColor) -> ThemeColor { ThemeColor(color.nsColor) }

    func palette(key: EditorColor) -> WindowTheme.PrimaryColorPalette {
        WindowTheme.PrimaryColorPalette(key: key.nsColor)
    }
}

extension WindowTheme.PrimaryColorPalette {
    init(key: NSColor) {
        let components = [key.redComponent, key.greenComponent, key.blueComponent].map { Double($0) }
        func stepped(_ components: [Double], by step: Double) -> [Double] {
            let top = components.max()!
            let bottom = components.min()!
            let lightness = (top + bottom) / 2
            let target = min(max(lightness + step, 0), 1)
            let span = 1 - abs(2 * lightness - 1)
            guard top > bottom, span > 0 else { return components.map { _ in target } }
            let scale = (1 - abs(2 * target - 1)) / span
            return components.map { target + ($0 - lightness) * scale }
        }
        func entry(_ range: ClosedRange<Double>) -> ThemeColor {
            var components = components
            let step = ThemeColor.luminance(of: components) < range.lowerBound ? 0.01 : -0.01
            let fits = {
                step > 0
                    ? ThemeColor.luminance(of: $0) >= range.lowerBound
                    : ThemeColor.luminance(of: $0) <= range.upperBound
            }
            for _ in 0..<100 where !fits(components) { components = stepped(components, by: step) }
            return ThemeColor(
                NSColor(colorSpace: key.colorSpace, components: components.map { CGFloat($0) } + [1], count: 4))
        }
        self.init(
            tintedLight: entry(0.85...0.95), midTone: entry(0.3...0.5), shaded: entry(0...0.5),
            shadedDark: entry(0...0.1))
    }
}

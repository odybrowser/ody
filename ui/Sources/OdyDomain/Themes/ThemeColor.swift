import Foundation

package struct ThemeColor: Hashable, Codable, Sendable {
    package enum ColorSpace: String, Codable, Sendable { case extendedSRGB }

    package var red: Double
    package var green: Double
    package var blue: Double
    package var alpha: Double
    package var colorSpace: ColorSpace

    package init(red: Double, green: Double, blue: Double, alpha: Double = 1) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
        colorSpace = .extendedSRGB
    }

    package static let white = ThemeColor(red: 1, green: 1, blue: 1)
    package static let black = ThemeColor(red: 0, green: 0, blue: 0)

    package func opacity(_ alpha: Double) -> ThemeColor {
        ThemeColor(red: red, green: green, blue: blue, alpha: alpha)
    }

    package var luminance: Double { Self.luminance(of: [red, green, blue]) }

    package static func luminance(of components: [Double]) -> Double {
        zip(components, [0.2126, 0.7152, 0.0722]).reduce(0) { sum, pair in
            sum + pair.1 * (pair.0 >= 0.03928 ? pow((pair.0 + 0.055) / 1.055, 2.4) : pair.0 / 12.92)
        }
    }

    package func over(_ backdrop: ThemeColor) -> ThemeColor {
        let rest = backdrop.alpha * (1 - alpha)
        let total = alpha + rest
        guard total > 0 else { return opacity(0) }
        return ThemeColor(
            red: (red * alpha + backdrop.red * rest) / total, green: (green * alpha + backdrop.green * rest) / total,
            blue: (blue * alpha + backdrop.blue * rest) / total, alpha: total)
    }

    package func contrast(over backdrop: ThemeColor) -> Double {
        let luminances = [over(backdrop).luminance, backdrop.luminance]
        return (luminances.max()! + 0.05) / (luminances.min()! + 0.05)
    }
}

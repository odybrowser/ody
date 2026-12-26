import Foundation
import OdyApplication

package struct EditorColor: Hashable, Sendable {
    package var hue: Double
    package var saturation: Double
    package var lightness: Double

    package init(hue: Double, saturation: Double, lightness: Double) {
        (self.hue, self.saturation, self.lightness) = (hue, saturation, lightness)
    }

    package init(red: Double, green: Double, blue: Double) {
        let (top, bottom) = (max(red, green, blue), min(red, green, blue))
        lightness = (top + bottom) / 2
        let chroma = top - bottom
        guard chroma > 0 else {
            (hue, saturation) = (0, 0)
            return
        }
        saturation = lightness > 0.5 ? chroma / (2 - top - bottom) : chroma / (top + bottom)
        let sector =
            top == red
            ? ((green - blue) / chroma).truncatingRemainder(dividingBy: 6)
            : top == green ? (blue - red) / chroma + 2 : (red - green) / chroma + 4
        hue = (sector < 0 ? sector + 6 : sector) / 6
    }

    package var components: [Double] {
        func component(_ n: Double) -> Double {
            let k = (n + hue * 12).truncatingRemainder(dividingBy: 12)
            return lightness - saturation * min(lightness, 1 - lightness) * max(-1, min(k - 3, 9 - k, 1))
        }
        return [component(0), component(8), component(4)]
    }

    package func turned(by degrees: Double) -> EditorColor {
        var hue = remainder(hue + degrees / 360, 1)
        if hue < 0 { hue += 1 }
        return EditorColor(hue: hue, saturation: saturation, lightness: lightness)
    }
}

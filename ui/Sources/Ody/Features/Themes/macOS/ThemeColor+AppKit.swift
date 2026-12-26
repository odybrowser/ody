import AppKit
import OdyApplication
import OdyDomain
import SwiftUI

extension ThemeColor {
    init(displayP3 hex: UInt32) {
        self.init(
            NSColor(
                displayP3Red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: 1))
    }

    init(_ color: NSColor) {
        let color = color.usingColorSpace(.extendedSRGB) ?? color
        self.init(
            red: color.redComponent, green: color.greenComponent, blue: color.blueComponent,
            alpha: color.alphaComponent)
    }

    var color: Color { Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha) }

    var nsColor: NSColor {
        NSColor(colorSpace: .extendedSRGB, components: [red, green, blue, alpha].map { CGFloat($0) }, count: 4)
    }

    func darkened(by amount: Double) -> ThemeColor {
        guard amount > 0 else { return self }
        let color = NSColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
        return ThemeColor(
            NSColor(
                colorSpace: .sRGB, hue: color.hueComponent, saturation: color.saturationComponent,
                brightness: max(0, color.brightnessComponent - amount), alpha: alpha))
    }
}

extension EditorColor {
    init(_ color: NSColor) {
        let color = color.usingColorSpace(.displayP3) ?? color
        self.init(
            red: Double(color.redComponent), green: Double(color.greenComponent), blue: Double(color.blueComponent))
    }

    var nsColor: NSColor {
        NSColor(colorSpace: .displayP3, components: components.map { CGFloat($0) } + [1], count: 4)
    }
}

extension WindowTheme.Appearance {
    var colorScheme: ColorScheme { self == .dark ? .dark : .light }
}

extension WindowTheme.AppearanceBased {
    subscript(scheme: ColorScheme) -> Value { self[appearance: scheme == .dark ? .dark : .light] }
}

extension WindowTheme.AppearanceBased where Value == WindowTheme.Appearance {
    func resolved(against appearance: NSAppearance) -> NSAppearance.Name {
        let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        return self[appearance: dark ? .dark : .light] == .dark ? .darkAqua : .aqua
    }
}

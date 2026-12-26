import AppKit
import OdyDomain

extension WindowTheme {
    static let `default`: WindowTheme = {
        func background(
            _ first: UInt32, _ second: UInt32, _ intensity: Double, _ translucency: TranslucencyStyle,
            _ appearance: Appearance
        ) -> Background {
            Background(
                style: .color(
                    .blendedGradient(
                        BlendedGradient(
                            baseColors: [ThemeColor(displayP3: first), ThemeColor(displayP3: second)],
                            overlayColors: [], translucencyStyle: translucency,
                            modifiers: BlendedBackgroundModifiers(
                                noiseFactor: 0, intensityFactor: intensity, overlay: .grain),
                            wheel: .complimentary))),
                contentOverBackgroundAppearance: appearance, isVibrant: false)
        }
        let brandBlue =
            NSColor(displayP3Red: 49 / 255, green: 57 / 255, blue: 251 / 255, alpha: 1).usingColorSpace(.extendedSRGB)!
        let palette = PrimaryColorPalette(key: brandBlue)
        return WindowTheme(
            background: .appearanceBased(
                light: background(0xC8CAFE, 0xFFE6E6, 0.5, .light, .light),
                dark: background(0x01021E, 0x17011E, 0.8, .dark, .dark)),
            windowAppearance: nil, primaryColorPalette: palette,
            semanticColorPalette: .appearanceBased(
                light: SemanticColorPalette(palette, .light), dark: SemanticColorPalette(palette, .dark)))
    }()

    static let incognito: WindowTheme = {
        let color = NSColor(displayP3Red: 0.054, green: 0.06, blue: 0.075, alpha: 1)
        return WindowTheme(
            background: .single(
                Background(
                    style: .color(.basicColor(BasicColor(color: ThemeColor(color), translucencyStyle: .dark))),
                    contentOverBackgroundAppearance: .dark, isVibrant: false)),
            windowAppearance: .single(.dark), primaryColorPalette: WindowTheme.default.primaryColorPalette,
            semanticColorPalette: WindowTheme.default.semanticColorPalette)
    }()
}

extension WindowTheme.AppearanceBased<WindowTheme.Background> {
    static let unthemed: Self = {
        func background(_ color: NSColor, _ appearance: WindowTheme.Appearance) -> WindowTheme.Background {
            WindowTheme.Background(
                style: .color(
                    .basicColor(
                        WindowTheme.BasicColor(
                            color: ThemeColor(color), translucencyStyle: appearance == .dark ? .dark : .light))),
                contentOverBackgroundAppearance: appearance, isVibrant: false)
        }
        return .appearanceBased(
            light: background(NSColor(displayP3Red: 0.99, green: 0.99, blue: 1, alpha: 0.65), .light),
            dark: background(NSColor(displayP3Red: 0.08, green: 0.11, blue: 0.19, alpha: 0.5), .dark))
    }()
}

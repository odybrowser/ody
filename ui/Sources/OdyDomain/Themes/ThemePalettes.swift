extension WindowTheme {
    package struct PrimaryColorPalette: Hashable, Codable, Sendable {
        package var tintedLight: ThemeColor
        package var midTone: ThemeColor
        package var shaded: ThemeColor
        package var shadedDark: ThemeColor

        package init(tintedLight: ThemeColor, midTone: ThemeColor, shaded: ThemeColor, shadedDark: ThemeColor) {
            self.tintedLight = tintedLight
            self.midTone = midTone
            self.shaded = shaded
            self.shadedDark = shadedDark
        }
    }

    package struct SemanticColorPalette: Hashable, Codable, Sendable {
        package var foregroundPrimary: ThemeColor
        package var foregroundSecondary: ThemeColor
        package var foregroundTertiary: ThemeColor
        package var maxContrastColor: ThemeColor
        package var minContrastColor: ThemeColor
        package var backgroundExtra: ThemeColor
        package var background: ThemeColor
        package var focus: ThemeColor
        package var hover: ThemeColor
        package var cutoutColor: ThemeColor
        package var title: ThemeColor
        package var subtitle: ThemeColor

        package init(_ palette: PrimaryColorPalette, _ appearance: Appearance) {
            let dark = palette.shadedDark
            switch appearance {
            case .light:
                foregroundPrimary = palette.shaded
                foregroundSecondary = palette.midTone
                foregroundTertiary = palette.tintedLight
                maxContrastColor = dark
                minContrastColor = palette.tintedLight
                backgroundExtra = dark.opacity(0.01).over(.white)
                background = dark.opacity(0.1).over(.white)
                focus = dark.opacity(0.5).over(.white)
                hover = dark.opacity(0.2).over(.white)
                cutoutColor = palette.tintedLight
                title = dark.opacity(0.3).over(.black)
                subtitle = dark.opacity(0.4).over(.white)
            case .dark:
                foregroundPrimary = palette.tintedLight
                foregroundSecondary = palette.midTone
                foregroundTertiary = palette.shaded
                maxContrastColor = palette.tintedLight
                minContrastColor = dark
                backgroundExtra = dark.opacity(0.15).over(.black)
                background = dark.opacity(0.3).over(.black)
                focus = dark.opacity(0.65).over(.white.opacity(0.45))
                hover = dark.opacity(0.35).over(.white.opacity(0.2))
                cutoutColor = dark
                title = dark.opacity(0.15).over(.white)
                subtitle = palette.tintedLight.opacity(0.5).over(.black)
            }
        }
    }
}

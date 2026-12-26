extension WindowTheme {
    package struct BlendedGradient: Hashable, Codable, Sendable {
        package var baseColors: [ThemeColor]
        package var overlayColors: [ThemeColor]
        package var translucencyStyle: TranslucencyStyle
        package var modifiers: BlendedBackgroundModifiers
        package var wheel: Wheel

        package init(
            baseColors: [ThemeColor], overlayColors: [ThemeColor], translucencyStyle: TranslucencyStyle,
            modifiers: BlendedBackgroundModifiers, wheel: Wheel
        ) {
            self.baseColors = baseColors
            self.overlayColors = overlayColors
            self.translucencyStyle = translucencyStyle
            self.modifiers = modifiers
            self.wheel = wheel
        }
    }

    package struct BlendedSingleColor: Hashable, Codable, Sendable {
        package var color: ThemeColor
        package var translucencyStyle: TranslucencyStyle
        package var modifiers: BlendedBackgroundModifiers

        package init(color: ThemeColor, translucencyStyle: TranslucencyStyle, modifiers: BlendedBackgroundModifiers) {
            self.color = color
            self.translucencyStyle = translucencyStyle
            self.modifiers = modifiers
        }
    }

    package struct BasicColor: Hashable, Codable, Sendable {
        package var color: ThemeColor
        package var translucencyStyle: TranslucencyStyle

        package init(color: ThemeColor, translucencyStyle: TranslucencyStyle) {
            self.color = color
            self.translucencyStyle = translucencyStyle
        }
    }

    package struct BlendedBackgroundModifiers: Hashable, Codable, Sendable {
        package var noiseFactor: Double
        package var intensityFactor: Double
        package var overlay: Overlay

        package init(noiseFactor: Double, intensityFactor: Double, overlay: Overlay) {
            self.noiseFactor = noiseFactor
            self.intensityFactor = intensityFactor
            self.overlay = overlay
        }
    }
}

package struct WindowTheme: Hashable, Codable, Sendable {
    package var background: AppearanceBased<Background>
    package var windowAppearance: AppearanceBased<Appearance>?
    package var primaryColorPalette: PrimaryColorPalette
    package var semanticColorPalette: AppearanceBased<SemanticColorPalette>

    package init(
        background: AppearanceBased<Background>, windowAppearance: AppearanceBased<Appearance>?,
        primaryColorPalette: PrimaryColorPalette, semanticColorPalette: AppearanceBased<SemanticColorPalette>
    ) {
        self.background = background
        self.windowAppearance = windowAppearance
        self.primaryColorPalette = primaryColorPalette
        self.semanticColorPalette = semanticColorPalette
    }

    package enum Appearance: String, Hashable, Codable, Sendable {
        case light, dark
    }

    package enum AppearanceBased<Value: Hashable & Codable & Sendable>: Hashable, Codable, Sendable {
        case single(Value)
        case appearanceBased(light: Value, dark: Value)

        package subscript(appearance appearance: Appearance) -> Value {
            switch self {
            case .single(let value): value
            case .appearanceBased(let light, let dark): appearance == .dark ? dark : light
            }
        }
    }

    package struct Background: Hashable, Codable, Sendable {
        package var style: Style
        package var contentOverBackgroundAppearance: Appearance
        package var isVibrant: Bool

        package init(style: Style, contentOverBackgroundAppearance: Appearance, isVibrant: Bool) {
            self.style = style
            self.contentOverBackgroundAppearance = contentOverBackgroundAppearance
            self.isVibrant = isVibrant
        }
    }

    package enum Style: Hashable, Codable, Sendable {
        case color(ColorStyle)
    }

    package enum ColorStyle: Hashable, Codable, Sendable {
        case blendedGradient(BlendedGradient)
        case blendedSingleColor(BlendedSingleColor)
        case basicColor(BasicColor)
    }

    package enum TranslucencyStyle: String, Hashable, Codable, Sendable {
        case light, dark, auto
    }

    package enum Wheel: Hashable, Codable, Sendable {
        case complimentary, analogous
    }

    package enum Overlay: String, Hashable, Codable, CaseIterable, Sendable {
        case grain, sand, denim, tweed
    }
}

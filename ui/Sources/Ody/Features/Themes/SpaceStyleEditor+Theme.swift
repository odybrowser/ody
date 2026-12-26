import OdyApplication
import OdyDomain

extension SpaceStyleEditor {
    package func theme(using conversion: any ThemeColorConversion) -> WindowTheme? {
        theme(for: state, using: conversion)
    }

    package func theme(for state: State, using conversion: any ThemeColorConversion) -> WindowTheme? {
        if state.hasSameColors(as: initialState) { return original(with: state) }
        guard let key = state.primaryColor else { return nil }
        let colors = Self.companions(of: key, count: state.numberOfColors, wheel: state.wheel)
            .map(conversion.themeColor)
        let modifiers = state.modifiers
        let style: WindowTheme.ColorStyle =
            switch colors.count {
            case 1:
                .blendedSingleColor(
                    WindowTheme.BlendedSingleColor(color: colors[0], translucencyStyle: .light, modifiers: modifiers))
            case 2:
                .blendedGradient(
                    WindowTheme.BlendedGradient(
                        baseColors: colors, overlayColors: [], translucencyStyle: .light, modifiers: modifiers,
                        wheel: state.wheel))
            default:
                .blendedGradient(
                    WindowTheme.BlendedGradient(
                        baseColors: Array(colors.prefix(2)), overlayColors: [.black.opacity(0), colors[2]],
                        translucencyStyle: .light, modifiers: modifiers, wheel: state.wheel))
            }
        let palette = conversion.palette(key: key)
        let light = WindowTheme.SemanticColorPalette(palette, .light)
        let dark = WindowTheme.SemanticColorPalette(palette, .dark)
        let background = conversion.themeColor(key)
        return WindowTheme(
            background: .single(
                WindowTheme.Background(
                    style: .color(style),
                    contentOverBackgroundAppearance: dark.title.contrast(over: background)
                        >= light.title.contrast(over: background) ? .dark : .light,
                    isVibrant: true)),
            windowAppearance: state.windowAppearance, primaryColorPalette: palette,
            semanticColorPalette: .appearanceBased(light: light, dark: dark))
    }

    private func original(with state: State) -> WindowTheme? {
        guard var theme = originalTheme else { return nil }
        theme.windowAppearance = state.windowAppearance
        guard state.modifiers != initialState.modifiers, case .single(var background) = theme.background
        else { return theme }
        switch background.style {
        case .color(.blendedGradient(var gradient)):
            gradient.modifiers = state.modifiers
            background.style = .color(.blendedGradient(gradient))
        case .color(.blendedSingleColor(var single)):
            single.modifiers = state.modifiers
            background.style = .color(.blendedSingleColor(single))
        case .color(.basicColor(let basic)):
            background.style = .color(
                .blendedSingleColor(
                    .init(color: basic.color, translucencyStyle: basic.translucencyStyle, modifiers: state.modifiers)))
        }
        theme.background = .single(background)
        return theme
    }
}

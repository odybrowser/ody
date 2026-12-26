import Foundation
import OdyApplication
import OdyDomain

package struct SpaceStyleEditor: Equatable, Sendable {
    package static let maxColors = 3
    package static let padReach = 0.99
    package static let emptyStateText = "Tap to pick a color for this space"

    package let originalTheme: WindowTheme?
    let initialState: State
    package private(set) var state: State
    package private(set) var detents = 0
    private let savedColors: [EditorColor]
    private var gestureStart: State?

    package struct State: Equatable, Sendable {
        package var primaryColor: EditorColor?
        package var numberOfColors = 0
        package var noiseFactor = 0.0
        package var overlay = WindowTheme.Overlay.grain
        package var intensityFactor = 0.8
        package var wheel = WindowTheme.Wheel.complimentary
        package var saturation = 1.0
        package var lightnessRange: ClosedRange<Double> = 0.01...0.97
        package var windowAppearance: WindowTheme.AppearanceBased<WindowTheme.Appearance>?
    }

    package struct ColorSet: Hashable, Sendable {
        package let keyColor: EditorColor
        package var companions = 0
        package var wheel = WindowTheme.Wheel.complimentary

        package init(keyColor: EditorColor, companions: Int = 0, wheel: WindowTheme.Wheel = .complimentary) {
            self.keyColor = keyColor
            self.companions = companions
            self.wheel = wheel
        }

        package var colors: [EditorColor] {
            SpaceStyleEditor.companions(of: keyColor, count: companions + 1, wheel: wheel)
        }
    }

    package enum NoiseGesture: Sendable { case drag, dialClick }

    package init(theme: WindowTheme? = nil, using conversion: any ThemeColorConversion) {
        originalTheme = theme
        initialState = Self.controls(for: theme, using: conversion)
        state = initialState
        if case .single(let background)? = theme?.background,
            case .color(.blendedGradient(let gradient)) = background.style
        {
            savedColors = (gradient.baseColors + gradient.overlayColors.suffix(1)).map(conversion.editorColor)
        } else {
            savedColors = []
        }
    }

    package var colors: [EditorColor] {
        if state.hasSameColors(as: initialState), !savedColors.isEmpty { return savedColors }
        return state.primaryColor.map { Self.companions(of: $0, count: state.numberOfColors, wheel: state.wheel) } ?? []
    }

    package var canAddColor: Bool { state.primaryColor != nil && state.numberOfColors < Self.maxColors }
    package var canRemoveColor: Bool { state.numberOfColors != 0 }

    package var knobs: [(color: EditorColor, point: CGPoint)] {
        let range = state.lightnessRange
        let span = range.upperBound - range.lowerBound
        return colors.map { color in
            let reach = span == 0 ? 0 : Self.padReach * min(max((color.lightness - range.lowerBound) / span, 0), 1)
            let angle = color.hue * 2 * .pi
            return (color, CGPoint(x: reach * cos(angle), y: reach * sin(angle)))
        }
    }

    package static func companions(of key: EditorColor, count: Int, wheel: WindowTheme.Wheel) -> [EditorColor] {
        let turns: [Double] =
            switch (count, wheel) {
            case (...1, _): []
            case (2, .analogous): [40]
            case (2, .complimentary): [180]
            case (_, .analogous): [40, -40]
            case (_, .complimentary): [150, 210]
            }
        return [key] + turns.map(key.turned(by:))
    }

    static func automaticRange(around lightness: Double) -> ClosedRange<Double> {
        max(lightness - 0.25, 0.01)...min(lightness + 0.25, 0.97)
    }

    private static func controls(for theme: WindowTheme?, using conversion: any ThemeColorConversion) -> State {
        var state = State(windowAppearance: theme?.windowAppearance)
        guard case .single(let background)? = theme?.background, case .color(let style) = background.style else {
            return state
        }
        let key: ThemeColor
        switch style {
        case .basicColor(let basic):
            key = basic.color
            state.intensityFactor = 0
        case .blendedSingleColor(let single):
            key = single.color
            state.numberOfColors = 1
            state.apply(single.modifiers)
        case .blendedGradient(let gradient):
            guard let first = gradient.baseColors.first else { return state }
            key = first
            state.numberOfColors = gradient.overlayColors.isEmpty ? 2 : 3
            state.wheel = gradient.wheel
            state.apply(gradient.modifiers)
        }
        let color = conversion.editorColor(key)
        state.primaryColor = color
        state.saturation = max(color.saturation, 0.01)
        state.lightnessRange = automaticRange(around: color.lightness)
        return state
    }

    mutating func change(_ edit: (inout State) -> Void) {
        edit(&state)
    }

    mutating func beginGesture() {
        if gestureStart == nil { gestureStart = state }
    }

    mutating func endGesture() -> State? {
        defer { gestureStart = nil }
        return gestureStart.flatMap { $0 == state ? nil : $0 }
    }

    mutating func noteDetent(from old: Double, to new: Double, every step: Double) {
        guard new != old else { return }
        let span = min(old, new)...max(old, new)
        if stride(from: 0.0, through: 1, by: step).contains(where: span.contains) { detents += 1 }
    }
}

extension SpaceStyleEditor.State {
    func hasSameColors(as other: Self) -> Bool {
        primaryColor == other.primaryColor && numberOfColors == other.numberOfColors && wheel == other.wheel
    }

    var modifiers: WindowTheme.BlendedBackgroundModifiers {
        .init(noiseFactor: noiseFactor, intensityFactor: intensityFactor, overlay: overlay)
    }

    mutating func apply(_ modifiers: WindowTheme.BlendedBackgroundModifiers) {
        noiseFactor = modifiers.noiseFactor
        intensityFactor = modifiers.intensityFactor
        overlay = modifiers.overlay
    }
}

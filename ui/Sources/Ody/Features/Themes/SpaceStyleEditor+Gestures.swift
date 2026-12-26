import Foundation
import OdyApplication
import OdyDomain

extension SpaceStyleEditor {
    package mutating func didDragColorKnob(to point: CGPoint) {
        beginGesture()
        let hue = (atan2(point.y, point.x) * 180 / .pi + 360).truncatingRemainder(dividingBy: 360) / 360
        let reach = min(max(hypot(point.x, point.y) / Self.padReach, 0), 1)
        change { state in
            let range = state.lightnessRange
            state.primaryColor = EditorColor(
                hue: hue, saturation: state.saturation,
                lightness: range.lowerBound + reach * (range.upperBound - range.lowerBound))
            state.numberOfColors = max(state.numberOfColors, 1)
        }
    }

    package mutating func didEndGesture() -> State? { endGesture() }

    package mutating func didAddColor() -> State? {
        guard canAddColor else { return nil }
        let old = state
        change { $0.numberOfColors += 1 }
        return old
    }

    package mutating func didRemoveColor() -> State? {
        guard canRemoveColor else { return nil }
        let old = state
        change { state in
            state.numberOfColors -= 1
            if state.numberOfColors < 2 { state.wheel = .complimentary }
            if state.numberOfColors == 0 { state = State(windowAppearance: state.windowAppearance) }
        }
        return old
    }

    package mutating func didSelectColorSet(_ set: ColorSet) -> State? {
        let old = state
        change { state in
            state.primaryColor = set.keyColor
            state.numberOfColors = min(set.companions + 1, Self.maxColors)
            state.wheel = set.wheel
            state.saturation = max(set.keyColor.saturation, 0.01)
            state.lightnessRange = Self.automaticRange(around: set.keyColor.lightness)
        }
        return old.hasSameColors(as: state) ? nil : old
    }

    package mutating func didUpdateIntensityFactor(_ value: Double) {
        beginGesture()
        let new = min(max(value, 0), 1)
        noteDetent(from: state.intensityFactor, to: new, every: 0.2)
        change { $0.intensityFactor = new }
    }

    package mutating func didUpdateNoiseFactor(_ value: Double, _ gesture: NoiseGesture) -> State? {
        let new = (min(max(value, 0), 1) * 20).rounded() / 20
        switch gesture {
        case .drag:
            beginGesture()
            noteDetent(from: state.noiseFactor, to: new, every: 0.1)
            change { $0.noiseFactor = new }
            return nil
        case .dialClick:
            guard new != state.noiseFactor else { return nil }
            let old = state
            change { $0.noiseFactor = new }
            return old
        }
    }

    package mutating func didTapNoiseKnob() -> State? {
        let old = state
        change { state in
            if state.noiseFactor == 0 {
                state.noiseFactor = 0.8
            } else if let next = WindowTheme.Overlay.allCases.drop(while: { $0 != state.overlay }).dropFirst().first {
                state.overlay = next
            } else {
                state.noiseFactor = 0
                state.overlay = .grain
            }
        }
        return old
    }

    package mutating func didClearWindowAppearance() -> State? {
        let old = state
        change { $0.windowAppearance = nil }
        return old.windowAppearance == nil ? nil : old
    }
}

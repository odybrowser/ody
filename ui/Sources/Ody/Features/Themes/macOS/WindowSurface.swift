import OdyDomain
import SwiftUI

struct WindowSurface: View {
    typealias Next = (background: WindowTheme.Background, progress: Double)

    enum Renderer { case metal, swiftUI }

    let background: WindowTheme.Background
    var next: Next?
    var window: CGRect?
    var renderer = Renderer.metal
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.controlActiveState) private var activeState
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        ZStack {
            WindowMaterial(material: background.material, blendingMode: .behindWindow, state: .active)
                .frame(width: 1, height: 1)
            WindowMaterial(material: background.material, blendingMode: .behindWindow)
            if let next, next.background.material != background.material {
                WindowMaterial(material: next.background.material, blendingMode: .behindWindow)
                    .opacity(next.progress)
            }
            if let window {
                Color.clear
                    .overlay(alignment: .topLeading) {
                        colors
                            .frame(width: window.width, height: window.height)
                            .offset(x: window.minX, y: window.minY)
                    }
                    .clipped()
            } else {
                colors
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var colors: some View {
        ZStack {
            layer(background).opacity(1 - (next?.progress ?? 0))
            if let next {
                layer(next.background).opacity(next.progress).blendMode(.plusLighter)
            }
        }
        .compositingGroup()
    }

    private func layer(_ background: WindowTheme.Background) -> some View {
        ZStack {
            let alpha = background.alpha
            let underlay = min(alpha, 0.5)
            ThemeColors(
                style: background.style, alpha: alpha,
                underlay: colorScheme == .dark ? .black.opacity(0.35 * underlay) : .white.opacity(underlay),
                renderer: renderer)
            texture(background.modifiers)
        }
        .compositingGroup()
    }

    @ViewBuilder private func texture(_ modifiers: WindowTheme.BlendedBackgroundModifiers?) -> some View {
        if let modifiers, modifiers.noiseFactor > 0 {
            let gain =
                switch modifiers.overlay {
                case .grain: 0.8
                case .sand: 0.15
                case .denim: 0.6
                case .tweed: 0.4
                }
            Image(decorative: WindowTexture.image(modifiers.overlay), scale: displayScale)
                .resizable(resizingMode: .tile)
                .blendMode(.multiply)
                .opacity(modifiers.noiseFactor * gain * (activeState == .inactive ? 0.25 : 1))
        }
    }
}

extension WindowTheme.Background {
    fileprivate var translucencyStyle: WindowTheme.TranslucencyStyle {
        switch style {
        case .color(.blendedGradient(let gradient)): gradient.translucencyStyle
        case .color(.blendedSingleColor(let single)): single.translucencyStyle
        case .color(.basicColor(let basic)): basic.translucencyStyle
        }
    }

    fileprivate var modifiers: WindowTheme.BlendedBackgroundModifiers? {
        switch style {
        case .color(.blendedGradient(let gradient)): gradient.modifiers
        case .color(.blendedSingleColor(let single)): single.modifiers
        case .color(.basicColor): nil
        }
    }

    fileprivate var material: NSVisualEffectView.Material {
        switch translucencyStyle {
        case .light: NSVisualEffectView.Material(rawValue: 1)!
        case .dark: NSVisualEffectView.Material(rawValue: 2)!
        case .auto: .windowBackground
        }
    }

    fileprivate var alpha: Double {
        if case .color(.basicColor(let basic)) = style { return basic.color.alpha }
        return modifiers.map { 0.2 + 0.55 * $0.intensityFactor } ?? 1
    }
}

struct WindowMaterial: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode
    var state = NSVisualEffectView.State.followsWindowActiveState

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.blendingMode = blendingMode
        view.state = state
        view.isEmphasized = true
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
        view.material = material
    }
}

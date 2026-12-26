import SwiftUI

struct ChromeButtonStyle: ButtonStyle {
    var showsHover = false

    func makeBody(configuration: Configuration) -> some View {
        Glyph(configuration: configuration, showsHover: showsHover)
    }

    private struct Glyph: View {
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.theme) private var theme
        @State private var hovering = false
        let configuration: Configuration
        let showsHover: Bool

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
            let lit = showsHover && isEnabled
            configuration.label
                .foregroundStyle(isEnabled ? theme.icon : theme.disabledIcon)
                .background {
                    if lit, configuration.isPressed {
                        shape.fill(theme.itemHoveredFill)
                    } else if lit, hovering {
                        shape.fill(theme.dockHoverFill)
                    }
                }
                .contentShape(Rectangle())
                .onHover { hovering = $0 }
        }
    }
}

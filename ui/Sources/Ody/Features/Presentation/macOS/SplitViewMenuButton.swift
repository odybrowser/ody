import AppKit
import OdyApplication
import OdyDomain
import SwiftUI

struct SplitViewMenuButton: View {
    let panes: any SplitPaneActions

    var body: some View {
        PointerMenuButton {
            let item = { (title: String, index: Int, orientation: TabLayout.Orientation) in
                MenuActionItem(title) { [panes] in panes.add(at: index, orientation: orientation) }
            }
            let menu = NSMenu()
            menu.items = [
                item("Add Right Split", 1, .horizontal), item("Add Left Split", 0, .horizontal), .separator(),
                item("Add Top Split", 0, .vertical), item("Add Bottom Split", 1, .vertical),
            ]
            return menu
        } label: {
            Image(systemName: "square.split.2x1")
                .font(.system(size: 14))
                .frame(width: 32, height: 24)
        }
        .buttonStyle(Style())
        .disabled(!panes.canAdd)
        .odyToolTip("Split View Options")
        .accessibilityLabel("Split View Menu")
    }

    private struct Style: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View { Glyph(configuration: configuration) }

        private struct Glyph: View {
            let configuration: Configuration
            @Environment(\.isEnabled) private var isEnabled
            @Environment(\.theme) private var theme
            @State private var hovering = false

            var body: some View {
                let ink: Color = theme.isDark ? .white : .black
                configuration.label
                    .foregroundStyle(isEnabled ? ink.opacity(theme.isDark ? 0.67 : 0.55) : theme.disabledIcon)
                    .background(
                        ink.opacity(fill), in: RoundedRectangle(cornerRadius: 6)
                    )
                    .contentShape(Rectangle())
                    .onHover { hovering = $0 }
                    .animation(.easeOut(duration: 0.14), value: hovering)
            }

            private var fill: Double {
                guard isEnabled else { return 0 }
                if configuration.isPressed { return theme.isDark ? 0.13 : 0.09 }
                return hovering ? (theme.isDark ? 0.09 : 0.05) : 0
            }
        }
    }
}

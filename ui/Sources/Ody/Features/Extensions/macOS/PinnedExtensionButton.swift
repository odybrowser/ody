import ODK
import SwiftUI

struct ExtensionActionIcon: View {
    let action: ExtensionAction
    var size: CGFloat = 16

    var body: some View {
        Group {
            if let icon = action.icon {
                Image(nsImage: icon)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
            } else {
                Image(systemName: "puzzlepiece.extension.fill")
                    .font(.system(size: size * 0.8125))
            }
        }
        .frame(width: size, height: size)
        .opacity(action.isEnabled ? 1 : 0.4)
    }
}

struct PinnedExtensionButton: View {
    let extensions: WindowExtensions
    let action: ExtensionAction
    let size: CGSize
    var selectTab: (() -> Void)? = nil

    var body: some View {
        Button {
            selectTab?()
            extensions.run(action.id)
        } label: {
            ExtensionActionIcon(action: action)
                .frame(width: size.width, height: size.height)
                .contentShape(Rectangle())
        }
        .overlay {
            SecondaryClick {
                selectTab?()
                extensions.showMenu(for: action.id)
            }
        }
        .odyToolTip(action.tooltip.isEmpty ? action.name : action.tooltip)
        .accessibilityLabel(action.name)
    }
}

struct ToolbarExtensionHover: ViewModifier {
    @Environment(\.theme) private var theme
    @State private var hovering = false

    func body(content: Content) -> some View {
        let ink: Color = theme.isDark ? .white : .black
        content
            .buttonStyle(.plain)
            .background(
                ink.opacity(hovering ? (theme.isDark ? 0.09 : 0.05) : 0),
                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
            )
            .onHover { hovering = $0 }
            .animation(.easeOut(duration: 0.14), value: hovering)
    }
}

import ODK
import SwiftUI

struct ExtensionsSection: View {
    let extensions: WindowExtensions
    let dismiss: () -> Void
    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Extensions")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Button("Manage") {
                    dismiss()
                    extensions.perform(.manage)
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.tertiary)
                .opacity(hovering ? 1 : 0)
            }
            LazyVGrid(
                columns: Array(repeating: GridItem(.fixed(48), spacing: 8), count: 4), alignment: .leading, spacing: 8
            ) {
                ForEach(extensions.actions) { action in
                    ExtensionActionTile(extensions: extensions, action: action, dismiss: dismiss)
                }
                ExtensionTile(help: "Add Extension") {
                    dismiss()
                    extensions.perform(.add)
                } label: {
                    Image(systemName: "plus").font(.system(size: 13, weight: .semibold))
                }
            }
        }
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
    }
}

private struct ExtensionActionTile: View {
    let extensions: WindowExtensions
    let action: ExtensionAction
    let dismiss: () -> Void
    @State private var overTile = false
    @State private var overPin = false

    var body: some View {
        let pinned = action.pinnedPosition != nil
        ExtensionTile(help: action.tooltip.isEmpty ? action.name : action.tooltip) {
            dismiss()
            extensions.run(action.id)
        } menu: {
            extensions.showMenu(for: action.id)
            dismiss()
        } label: {
            ExtensionActionIcon(action: action)
        }
        .onHover { overTile = $0 }
        .overlay {
            if let picker = extensions.picker, picker.isHosted, picker.focusedExtension == action.id {
                RoundedRectangle(cornerRadius: 8).strokeBorder(.primary.opacity(0.9), lineWidth: 2)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            PinBadge(pinned: pinned) { extensions.togglePin(of: action) }
                .onHover { overPin = $0 }
                .offset(x: 4, y: 4)
                .opacity(pinned || overTile || overPin ? 1 : 0)
        }
    }
}

private struct ExtensionTile<Label: View>: View {
    let help: String
    let action: () -> Void
    var menu: (() -> Void)?
    @ViewBuilder let label: Label
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            label
                .frame(width: 48, height: 32)
                .background(.primary.opacity(hovering ? 0.12 : 0.06), in: RoundedRectangle(cornerRadius: 8))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .overlay { if let menu { SecondaryClick(action: menu) } }
        .odyToolTip(help)
    }
}

private struct PinBadge: View {
    let pinned: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            SiteControlsBadge(
                symbol: "pin.fill", font: .system(size: 7, weight: .bold), size: 14, opacity: pinned ? 1 : 0.4)
        }
        .buttonStyle(.plain)
        .odyToolTip(pinned ? "Unpin" : "Pin")
    }
}

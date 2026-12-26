import OdyApplication
import OdyDomain
import SwiftUI

struct SidebarPlusButton: View {
    let features: WindowFeatures
    let layout: WindowLayoutController
    @State private var isOpen = false
    @Environment(\.windowColorScheme) private var windowColorScheme

    var body: some View {
        Button {
            isOpen = true
        } label: {
            Image(systemName: isOpen ? "xmark" : "plus")
                .font(.system(size: 16, weight: .medium))
                .frame(width: 32, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(ChromeButtonStyle())
        .allowsHitTesting(!isOpen)
        .overlay(alignment: .topTrailing) {
            SpaceStyleEditorAnchor(isPresented: isOpen, above: true, onClose: { isOpen = false }) {
                SidebarPlusMenu(
                    features: features, palette: layout.chromeTheme.semanticColorPalette[windowColorScheme],
                    isDark: windowColorScheme == .dark
                ) { isOpen = false }
            }
            .frame(width: SidebarPlusMenu.width, height: 1)
            .offset(y: -2)
            .allowsHitTesting(false)
        }
        .onChange(of: isOpen) { layout.setHold(.popover, $1) }
    }
}

private struct SidebarPlusMenu: View {
    static let width: CGFloat = 210

    private struct Row: Identifiable {
        let title: String
        let symbol: String
        var shortcut = ""
        var action: (() -> Void)?

        var id: String { title }
    }

    let features: WindowFeatures
    let palette: WindowTheme.SemanticColorPalette
    let isDark: Bool
    let dismiss: () -> Void
    @State private var highlighted = "New Tab"

    var body: some View {
        let groups: [[Row]] = [
            [
                Row(title: "New Space", symbol: "plus.rectangle.on.rectangle") {
                    features.spaces.beginCreation(after: features.spacePages.shownSpace)
                },
                features.spacePages.kind == .main
                    ? Row(title: "New Folder", symbol: "folder") {
                        features.commands.perform(.outline(.newFolderIn(features.spacePages.shownSpace)))
                    } : Row(title: "New Folder", symbol: "folder"),
            ],
            [
                Row(title: "New Easel", symbol: "scribble", shortcut: "⌃⇧E"),
                Row(title: "New Boost", symbol: "wand.and.sparkles"),
            ],
            [
                features.panes.canAdd
                    ? Row(title: "New Split", symbol: "rectangle.split.2x1", shortcut: "⌃⇧=") {
                        features.panes.add(at: nil, orientation: .horizontal)
                    } : Row(title: "New Split", symbol: "rectangle.split.2x1", shortcut: "⌃⇧="),
                Row(title: "New Tab", symbol: "plus.square", shortcut: "⌘T") {
                    features.commandBar.open(.newTab)
                },
            ],
        ]
        VStack(spacing: 0) {
            ForEach(Array(groups.enumerated()), id: \.offset) { index, rows in
                if index > 0 {
                    Rectangle().fill(palette.hover.color).frame(height: 1).padding(.horizontal, 4).padding(.vertical, 8)
                }
                ForEach(rows) { row in item(row) }
            }
        }
        .padding(8)
        .frame(width: Self.width)
        .background(palette.backgroundExtra.color)
    }

    private func item(_ row: Row) -> some View {
        let enabled = row.action != nil
        return Button {
            dismiss()
            row.action?()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: row.symbol)
                    .font(.system(size: 17, weight: .medium))
                    .frame(width: 22)
                Text(row.title)
                    .font(.system(size: 13, weight: .medium))
                Spacer(minLength: 0)
                Text(row.shortcut)
                    .font(.system(size: 13))
                    .foregroundStyle(palette.subtitle.color)
            }
            .foregroundStyle(enabled ? (isDark ? Color.white : .black) : disabledInk)
            .padding(.leading, 8)
            .padding(.trailing, 11)
            .frame(height: 40)
            .background(
                enabled && highlighted == row.id ? palette.hover.color : .clear, in: RoundedRectangle(cornerRadius: 8)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .allowsHitTesting(enabled)
        .onHover { if $0, enabled { highlighted = row.id } }
    }

    private var disabledInk: Color {
        isDark ? Color(.sRGB, red: 0.475, green: 0.47, blue: 0.505) : Color(.sRGB, white: 0.67)
    }
}

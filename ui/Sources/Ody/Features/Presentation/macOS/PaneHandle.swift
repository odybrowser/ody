import AppKit
import OdyApplication
import SwiftUI

struct PaneHandle: View {
    let isVertical: Bool
    @State private var hovering = false
    @Environment(\.windowColorScheme) private var colorScheme

    var body: some View {
        let dark = colorScheme == .dark
        let ink = dark ? Color.white.opacity(hovering ? 0.49 : 0.2) : Color.black.opacity(hovering ? 0.37 : 0.19)
        let width = PaneMetrics.handle
        Color.clear
            .frame(width: isVertical ? nil : width, height: isVertical ? width : nil)
            .overlay {
                Capsule().fill(ink).frame(width: isVertical ? 24 : 2, height: isVertical ? 2 : 24)
            }
            .contentShape(Rectangle())
            .animation(.easeOut(duration: 0.16), value: hovering)
            .onHover { inside in
                hovering = inside
                if inside { (isVertical ? NSCursor.resizeUpDown : .resizeLeftRight).push() } else { NSCursor.pop() }
            }
    }
}

struct PaneDropSlot: View {
    @Environment(\.windowColorScheme) private var colorScheme

    var body: some View {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .strokeBorder(colorScheme == .dark ? Color.white.opacity(0.45) : .black.opacity(0.25), lineWidth: 2)
    }
}

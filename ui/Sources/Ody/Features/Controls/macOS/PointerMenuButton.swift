import AppKit
import SwiftUI

struct PointerMenuButton<Label: View>: View {
    var opensAbove = false
    var trackingChanged: ((Bool) -> Void)? = nil
    let menu: () -> NSMenu
    @ViewBuilder let label: Label
    @State private var anchor = Anchor()

    var body: some View {
        Button {
            guard let view = anchor.view, let event = NSApp.currentEvent else { return }
            let menu = menu()
            menu.appearance = view.window?.effectiveAppearance
            trackingChanged?(true)
            defer { trackingChanged?(false) }
            if opensAbove, let window = view.window {
                let center = NSPoint(x: view.bounds.midX + 4, y: view.bounds.midY)
                var point = window.convertPoint(toScreen: view.convert(center, to: nil))
                point.y += menu.size.height
                menu.popUp(positioning: nil, at: point, in: nil)
            } else {
                NSMenu.popUpContextMenu(menu, with: event, for: view)
            }
        } label: {
            label
        }
        .background(AnchorView(anchor: anchor))
    }

    @MainActor
    private final class Anchor {
        weak var view: NSView?
    }

    private struct AnchorView: NSViewRepresentable {
        let anchor: Anchor

        func makeNSView(context: Context) -> NSView {
            let view = NSView()
            anchor.view = view
            return view
        }

        func updateNSView(_ view: NSView, context: Context) { anchor.view = view }
    }
}

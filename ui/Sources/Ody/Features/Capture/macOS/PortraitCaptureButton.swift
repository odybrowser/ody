import AppKit
import ODK
import SwiftUI

struct PortraitCaptureButton: View {
    let capture: CaptureController
    let page: any Page
    let tabID: UUID
    @State private var anchor = NSView()
    @State private var hovered = false

    var body: some View {
        Button {
            capture.host?.select(tabID)
            capture.portrait.capture(page: page, in: capture, quick: true)
        } label: {
            Image(systemName: "camera.macro")
                .font(.system(size: 10))
                .frame(width: 16, height: 12)
                .overlay { RoundedRectangle(cornerRadius: 2).strokeBorder(lineWidth: 1) }
                .frame(width: 28, height: 28)
                .background(.foreground.opacity(hovered ? 0.12 : 0), in: RoundedRectangle(cornerRadius: 5))
                .contentShape(Rectangle())
        }
        .background { Anchor(view: anchor).allowsHitTesting(false) }
        .accessibilityLabel("Capture in Portrait Mode")
        .accessibilityAction(named: "Capture options") {
            capture.host?.select(tabID)
            capture.portrait.capture(page: page, in: capture, quick: false)
        }
        .onHover { inside in
            hovered = inside
            capture.portrait.hover(inside, anchor: anchor, page: page, capture: capture)
        }
        .onChange(of: page.url) { capture.portrait.leave(anchor: anchor) }
        .onDisappear { capture.portrait.leave(anchor: anchor) }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willResignActiveNotification)) { _ in
            capture.portrait.leave(anchor: anchor)
        }
    }

    private struct Anchor: NSViewRepresentable {
        let view: NSView
        func makeNSView(context: Context) -> NSView { view }
        func updateNSView(_ view: NSView, context: Context) {}
    }
}

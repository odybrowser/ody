import AppKit
import SwiftUI

struct ExtensionPickerHost: ViewModifier {
    let extensions: WindowExtensions
    @Binding var showingSiteControls: Bool
    var inToolbar = true
    var isFront = true
    @State private var monitor: Any?

    func body(content: Self.Content) -> some View {
        content
            .onChange(of: extensions.picker?.id) {
                guard $1 != nil else { return }
                if inToolbar { host() } else { DispatchQueue.main.async(execute: host) }
            }
            .onChange(of: showingSiteControls) { if !$1 { end() } }
            .onDisappear(perform: end)
    }

    private func host() {
        guard isFront, extensions.picker?.isHosted == false else { return }
        extensions.picker?.isHosted = true
        showingSiteControls = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged], handler: handle)
        if !NSEvent.modifierFlags.contains(.command) { select() }
    }

    private func handle(_ event: NSEvent) -> NSEvent? {
        guard event.modifierFlags.contains(.command) else {
            select()
            return nil
        }
        guard event.type == .keyDown else { return event }
        switch event.keyCode {
        case 123, 126: extensions.movePickerFocus(by: -1)
        case 124, 125, 14: extensions.movePickerFocus(by: 1)
        case 36: select()
        default: break
        }
        return nil
    }

    private func select() {
        let id = extensions.picker?.focusedExtension
        showingSiteControls = false
        end()
        if let id { extensions.run(id) }
    }

    private func end() {
        guard let monitor else { return }
        NSEvent.removeMonitor(monitor)
        self.monitor = nil
        extensions.picker = nil
    }
}

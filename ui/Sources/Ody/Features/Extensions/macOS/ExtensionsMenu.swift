import AppKit
import OdyApplication

@MainActor
final class ExtensionsMenu: NSObject, NSMenuDelegate {
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let controller = NSApp.orderedWindows.lazy.compactMap { $0.windowController as? any WindowCommandResponder }
            .first
        let extensions = controller?.features.extensions.installed ?? []
        for item in extensions {
            command(.run(item.id), titled: item.name, in: menu)
        }
        if extensions.isEmpty { menu.addItem(withTitle: "", action: nil, keyEquivalent: "") }
        command(.add, titled: "Add Extension…", in: menu)
        command(.manage, titled: "Manage Extensions…", in: menu)
        for item in menu.items { item.target = controller }
    }

    private func command(_ command: ExtensionCommand, titled title: String, in menu: NSMenu) {
        menu.addItem(
            withTitle: title, action: #selector(BrowserWindowController.performWindowCommand(_:)), keyEquivalent: ""
        ).windowCommand = .extensions(command)
    }
}

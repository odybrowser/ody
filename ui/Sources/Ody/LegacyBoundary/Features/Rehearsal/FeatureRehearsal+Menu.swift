#if DEBUG
    import AppKit

    extension FeatureRehearsal {
        func menu(
            _ id: String, perform: Bool, tools: Bool, collapse: Bool, in model: WindowModel
        ) throws -> [String: String] {
            guard let item = NSApp.mainMenu?.item(bound: id), let action = item.action else {
                throw Failure("no menu item \(id)")
            }
            let window =
                tools ? NSApp.windows.first { $0.windowController is DevToolsWindowController } : model.window
            guard let window else { throw Failure("no window to send \(id) from") }
            window.makeKey()
            let editor = window.firstResponder as? NSTextView
            if collapse { editor?.selectedRange = NSRange(location: 0, length: 0) }
            var notes = [
                "key": "\(NSApp.keyWindow === window)",
                "firstResponder": Self.name(editor?.delegate ?? window.firstResponder),
            ]
            let target = NSApp.target(forAction: action, to: nil, from: item) as AnyObject?
            let enabled = target.map { ($0 as? NSMenuItemValidation)?.validateMenuItem(item) ?? true } ?? false
            notes["target"] = Self.name(target)
            notes["enabled"] = "\(enabled)"
            if perform, enabled { notes["sent"] = "\(NSApp.sendAction(action, to: nil, from: item))" }
            if let editor = window.firstResponder as? NSTextView {
                notes["selection"] = "\(editor.selectedRange.length) of \(editor.string.utf16.count)"
            }
            return notes
        }

        private static func name(_ object: AnyObject?) -> String {
            object.map { "\(type(of: $0))" } ?? "none"
        }
    }

    extension NSMenu {
        fileprivate func item(bound id: String) -> NSMenuItem? {
            for item in items {
                if (item as? KeyBindableMenuItem)?.arcKeyBindingID == id { return item }
                if let found = item.submenu?.item(bound: id) { return found }
            }
            return nil
        }
    }
#endif

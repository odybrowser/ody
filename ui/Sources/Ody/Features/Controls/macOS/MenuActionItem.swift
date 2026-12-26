import AppKit
import OdyApplication

final class MenuActionItem: NSMenuItem {
    private let handler: (() -> Void)?

    init(_ title: String, submenu: NSMenu? = nil, enabled: Bool = true, _ handler: (() -> Void)? = nil) {
        self.handler = handler
        super.init(title: title, action: handler == nil ? nil : #selector(choose), keyEquivalent: "")
        target = self
        self.submenu = submenu
        isEnabled = enabled && (handler != nil || submenu != nil)
    }

    required init(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    @objc private func choose() { handler?() }
}

extension MenuActionItem {
    @MainActor
    convenience init(_ title: String, _ command: WindowCommand, in commands: WindowCommands) {
        let state = commands.state(of: command)
        self.init(title, enabled: state.isEnabled) { commands.perform(command) }
        if let isOn = state.isOn { self.state = isOn ? .on : .off }
    }
}

import ODK
import OdyApplication

@MainActor
final class DevToolsTarget: PageTools {
    private let tools: any PageDevTools

    init(_ tools: any PageDevTools) {
        self.tools = tools
    }

    var isOpen: Bool { tools.display != nil }
    func setOpen(_ open: Bool) { tools.setOpen(open) }
    func inspect() { tools.inspect() }
    func toggleConsole() { tools.toggleConsole() }
    func toggleNetwork() { tools.toggleNetwork() }
}

extension PageDevTools {
    func closeIfUndocked() {
        if display == .undocked { setOpen(false) }
    }
}

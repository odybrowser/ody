import AppKit
import ODK
import ODYCore
import Observation

@MainActor
@Observable
final class ChromiumPageDevTools: NSObject, PageDevTools, ODYPageDevToolsDelegate {
    private(set) var display: DevToolsDisplay?
    @ObservationIgnored private let core: ODYPageDevTools

    var view: NSView? { display == nil ? nil : core.view }

    init(core: ODYPageDevTools) {
        self.core = core
        super.init()
        core.delegate = self
    }

    func setOpen(_ open: Bool) { open ? core.open() : core.close() }

    func inspect() { core.openInspectView() }

    func toggleConsole() { toggle(panel: "console", open: core.openConsoleView) }

    func toggleNetwork() { toggle(panel: "network", open: core.openNetworkView) }

    func focus() { core.focus() }

    /// As ADK's console and network closures: the current panel decides, once the frontend answers.
    private func toggle(panel: String, open: @escaping () -> Void) {
        guard display != nil else { return open() }
        core.currentPanel { [core] current in
            MainActor.assumeIsolated { current == panel ? core.close() : open() }
        }
    }

    func devTools(_ devTools: ODYPageDevTools, displayAs display: ODYPageDevToolsDisplay) {
        let display: DevToolsDisplay =
            switch display {
            case .undocked: .undocked
            case .left: .left
            case .bottom: .bottom
            case .right: .right
            @unknown default: .right
            }
        if display != self.display { self.display = display }
    }

    func devToolsDidClose(_ devTools: ODYPageDevTools) { display = nil }

    /// As Arc's `onDevToolsNeedsFocus`: the frontend takes the keyboard.
    func devToolsNeedsFocus(_ devTools: ODYPageDevTools) { core.focus() }
}

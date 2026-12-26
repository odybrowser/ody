import Foundation

@MainActor
package protocol PageTools: AnyObject {
    var isOpen: Bool { get }
    func setOpen(_ open: Bool)
    func inspect()
    func toggleConsole()
    func toggleNetwork()
}

@MainActor
package protocol DeveloperHost: AnyObject {
    var frontTools: (any PageTools)? { get }
    var developerModeAddress: URL? { get }
    var isDeveloperModeOn: Bool { get }
    var hasTaskManager: Bool { get }
    func toggleDeveloperMode()
    func showTaskManager()
    func revealData()
    func copyInfo()
}

@MainActor
package final class DeveloperController: CommandHandling {
    package weak var host: (any DeveloperHost)?

    package init() {}

    package func state(of command: DeveloperCommand) -> CommandState {
        guard let host else { return .disabled }
        switch command {
        case .toggleTools, .inspect, .console, .network: return .enabled(host.frontTools != nil)
        case .toggleDeveloperMode:
            let hasAddress = host.developerModeAddress != nil
            let title =
                host.isDeveloperModeOn
                ? "Turn off Developer Mode for this site" : "Turn on Developer Mode for this site"
            return CommandState(isEnabled: hasAddress, title: title, isHidden: !hasAddress)
        case .taskManager: return .enabled(host.hasTaskManager)
        case .revealData, .copyInfo: return .enabled
        }
    }

    package func perform(_ command: DeveloperCommand) {
        guard let host else { return }
        let tools = host.frontTools
        switch command {
        case .toggleTools: tools.map { $0.setOpen(!$0.isOpen) }
        case .inspect: tools?.inspect()
        case .console: tools?.toggleConsole()
        case .network: tools?.toggleNetwork()
        case .toggleDeveloperMode: host.toggleDeveloperMode()
        case .taskManager: host.showTaskManager()
        case .revealData: host.revealData()
        case .copyInfo: host.copyInfo()
        }
    }
}

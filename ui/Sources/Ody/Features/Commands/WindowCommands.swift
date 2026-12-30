@MainActor
package final class WindowCommands {
    package var handlers: WindowCommandHandlers
    package var performing: (WindowCommand, () -> Void) -> Void = { $1() }
    private let situation: () -> WindowSituation

    package init(handlers: WindowCommandHandlers, situation: @escaping () -> WindowSituation) {
        self.handlers = handlers
        self.situation = situation
    }

    package func state(of command: WindowCommand) -> CommandState {
        let situation = situation()
        let command = CommandGate.target(of: command, in: situation)
        let own = handled(command)
        guard let restriction = CommandGate.restriction(on: command, in: situation) else { return own }
        return CommandState(
            isEnabled: false, title: restriction.title ?? own.title, isHidden: restriction.isHidden ?? own.isHidden,
            isOn: own.isOn)
    }

    package func perform(_ command: WindowCommand) {
        guard state(of: command).isEnabled else { return }
        let command = CommandGate.target(of: command, in: situation())
        performing(command) { run(command) }
    }

    private func run(_ command: WindowCommand) {
        switch command {
        case .navigation(let command): handlers.navigation.perform(command)
        case .find(let command): handlers.find.perform(command)
        case .commandBar(let command): handlers.commandBar.perform(command)
        case .tabs(let command): handlers.tabs.perform(command)
        case .panes(let command): handlers.panes.perform(command)
        case .outline(let command): handlers.outline.perform(command)
        case .spaces(let command): handlers.spaces.perform(command)
        case .library(let command): handlers.library.perform(command)
        case .peek(let command): handlers.peek.perform(command)
        case .capture(let command): handlers.capture.perform(command)
        case .developer(let command): handlers.developer.perform(command)
        case .extensions(let command): handlers.extensions.perform(command)
        case .little(let command): handlers.little.perform(command)
        case .chrome(let command): handlers.chrome.perform(command)
        }
    }

    private func handled(_ command: WindowCommand) -> CommandState {
        switch command {
        case .navigation(let command): handlers.navigation.state(of: command)
        case .find(let command): handlers.find.state(of: command)
        case .commandBar(let command): handlers.commandBar.state(of: command)
        case .tabs(let command): handlers.tabs.state(of: command)
        case .panes(let command): handlers.panes.state(of: command)
        case .outline(let command): handlers.outline.state(of: command)
        case .spaces(let command): handlers.spaces.state(of: command)
        case .library(let command): handlers.library.state(of: command)
        case .peek(let command): handlers.peek.state(of: command)
        case .capture(let command): handlers.capture.state(of: command)
        case .developer(let command): handlers.developer.state(of: command)
        case .extensions(let command): handlers.extensions.state(of: command)
        case .little(let command): handlers.little.state(of: command)
        case .chrome(let command): handlers.chrome.state(of: command)
        }
    }
}

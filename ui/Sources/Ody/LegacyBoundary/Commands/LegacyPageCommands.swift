import AppKit
import ODK
import OdyApplication

@MainActor
final class LegacyCommandBarCommands: CommandHandling {
    weak var model: WindowModel?

    func state(of command: CommandBarCommand) -> CommandState { .enabled }

    func perform(_ command: CommandBarCommand) {
        model?.openCommandBar(command == .newTab ? .newTab : .currentTab)
    }
}

@MainActor
final class LegacyPeekCommands: CommandHandling {
    weak var model: WindowModel?

    func state(of command: PeekCommand) -> CommandState {
        guard let model else { return .disabled }
        let peek = model.peek
        switch command {
        case .exit:
            return .enabled(
                peek != nil && model.commandBar == nil && model.dialog == nil && model.extensionRequest == nil
                    && model.frontPage?.fullscreenOrigin == nil && peek?.isTextFieldActive != true)
        case .expand:
            return CommandState(
                isEnabled: peek != nil, title: peek != nil ? "Open in \(model.space?.name ?? "")" : "Expand Peek",
                isHidden: peek == nil)
        }
    }

    func perform(_ command: PeekCommand) {
        switch command {
        case .exit: model?.closePeek()
        case .expand: model?.expandPeek()
        }
    }
}

@MainActor
final class LegacyCaptureCommands: CommandHandling {
    weak var model: WindowModel?

    func state(of command: CaptureCommand) -> CommandState { .enabled(model?.frontPage != nil) }

    func perform(_ command: CaptureCommand) {
        guard let model, let page = model.frontPage else { return }
        switch command {
        case .region: model.startRegionCapture(on: page)
        case .fullPage: model.captureFullPage(of: page)
        case .portrait: model.portraitCapture.capture(page: page, in: model, quick: false)
        }
    }
}

@MainActor
final class LegacyDeveloperCommands: CommandHandling {
    weak var model: WindowModel?
    private let engine: any BrowserApplication

    init(engine: any BrowserApplication) {
        self.engine = engine
    }

    func state(of command: DeveloperCommand) -> CommandState {
        guard let model else { return .disabled }
        switch command {
        case .toggleTools, .inspect, .console, .network: return .enabled(model.frontPage != nil)
        case .toggleDeveloperMode:
            let url = model.developerModeURL
            let title =
                model.developerMode.isEnabled(for: url)
                ? "Turn off Developer Mode for this site" : "Turn on Developer Mode for this site"
            return CommandState(isEnabled: url != nil, title: title, isHidden: url == nil)
        case .taskManager: return .enabled(engine.supportsTaskManager)
        case .revealData, .copyInfo: return .enabled
        }
    }

    func perform(_ command: DeveloperCommand) {
        guard let model else { return }
        let tools = model.frontPage?.devTools
        switch command {
        case .toggleTools: tools.map { $0.setOpen($0.display == nil) }
        case .inspect: tools?.inspect()
        case .console: tools?.toggleConsole()
        case .network: tools?.toggleNetwork()
        case .toggleDeveloperMode: model.developerMode.toggle(for: model.developerModeURL)
        case .taskManager: engine.showTaskManager()
        case .revealData: NSWorkspace.shared.activateFileViewerSelecting([AppEngine.dataDirectory])
        case .copyInfo: model.copyInfo(profileCount: engine.allProfiles().count)
        }
    }
}

@MainActor
final class LegacyExtensionCommands: CommandHandling {
    weak var model: WindowModel?

    func state(of command: ExtensionCommand) -> CommandState {
        guard let model else { return .disabled }
        switch command {
        case .add, .manage: return .enabled
        case .openPicker: return .enabled(model.canShowSiteControls)
        case .run(let id): return .enabled(model.extensionActions.contains { $0.id == id })
        }
    }

    func perform(_ command: ExtensionCommand) {
        switch command {
        case .add: model?.addExtension()
        case .manage: model?.manageExtensions()
        case .openPicker: model?.openExtensionsPicker()
        case .run(let id): model?.runExtension(id)
        }
    }
}

@MainActor
final class LegacyLittleCommands: CommandHandling {
    weak var model: WindowModel?

    func state(of command: LittleCommand) -> CommandState {
        guard let model else { return .disabled }
        let destination = model.littleDestinationSpace
        switch command {
        case .showMoveMenu: return .enabled(destination != nil)
        case .openInDestination:
            return CommandState(
                isEnabled: destination != nil && model.frontPage != nil, title: "Open in \(destination?.name ?? "")",
                isHidden: false)
        }
    }

    func perform(_ command: LittleCommand) {
        switch command {
        case .showMoveMenu: model?.little?.showsMoveMenu = true
        case .openInDestination: model?.openInLittleDestination()
        }
    }
}

@MainActor
final class LegacyChromeCommands: CommandHandling {
    weak var model: WindowModel?

    func state(of command: WindowChromeCommand) -> CommandState {
        CommandState(isEnabled: true, isOn: model?.window?.level == .floating)
    }

    func perform(_ command: WindowChromeCommand) {
        model?.window.map { $0.level = $0.level == .floating ? .normal : .floating }
    }
}

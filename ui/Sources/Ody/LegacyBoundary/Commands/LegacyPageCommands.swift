import AppKit
import ODK
import OdyApplication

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
final class LegacyChromeCommands: CommandHandling {
    weak var model: WindowModel?

    func state(of command: WindowChromeCommand) -> CommandState {
        CommandState(isEnabled: true, isOn: model?.window?.level == .floating)
    }

    func perform(_ command: WindowChromeCommand) {
        model?.window.map { $0.level = $0.level == .floating ? .normal : .floating }
    }
}

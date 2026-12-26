import AppKit
import ODK
import OdyApplication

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

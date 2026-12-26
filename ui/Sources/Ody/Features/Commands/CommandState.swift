import OdyApplication

package struct CommandState: Equatable, Sendable {
    package var isEnabled: Bool
    package var title: String?
    package var isHidden: Bool?
    package var isOn: Bool?

    package init(isEnabled: Bool, title: String? = nil, isHidden: Bool? = nil, isOn: Bool? = nil) {
        self.isEnabled = isEnabled
        self.title = title
        self.isHidden = isHidden
        self.isOn = isOn
    }

    package static let enabled = CommandState(isEnabled: true)
    package static let disabled = CommandState(isEnabled: false)
    package static let hidden = CommandState(isEnabled: false, isHidden: true)

    package static func enabled(_ isEnabled: Bool) -> CommandState { CommandState(isEnabled: isEnabled) }

    package func titled(_ title: String?) -> CommandState {
        var state = self
        state.title = title
        return state
    }
}

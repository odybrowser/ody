import AppKit
import ObjectiveC
import OdyApplication

@MainActor private var windowCommandKey: UInt8 = 0

extension NSMenuItem {
    @MainActor
    var windowCommand: WindowCommand? {
        get { objc_getAssociatedObject(self, &windowCommandKey) as? WindowCommand }
        set { objc_setAssociatedObject(self, &windowCommandKey, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC) }
    }

    @MainActor
    func apply(_ state: CommandState) -> Bool {
        if let title = state.title { self.title = title }
        if let isHidden = state.isHidden { self.isHidden = isHidden }
        if let isOn = state.isOn { self.state = isOn ? .on : .off }
        return state.isEnabled
    }
}

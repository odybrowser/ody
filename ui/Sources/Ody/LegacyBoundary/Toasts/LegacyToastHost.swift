import Foundation
import OdyApplication
import OdyDomain

@MainActor
final class LegacyToastHost: ToastHost {
    weak var model: WindowModel?

    var theme: WindowTheme { model?.theme ?? .default }

    func editShortcut(_ identifier: String) { model?.showShortcut(identifier) }
    func reveal(_ content: UUID) { model?.viewRestored(content) }
    func show(_ content: UUID) { model?.show(content) }
    func save(_ capture: URL) { model?.features.capture.saveFullPage(capture) }
}

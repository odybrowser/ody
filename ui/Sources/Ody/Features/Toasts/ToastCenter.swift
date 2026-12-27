import Foundation
import Observation
import OdyDomain

@MainActor
package protocol ToastHost: AnyObject {
    var theme: WindowTheme { get }
    func editShortcut(_ identifier: String)
    func reveal(_ content: UUID)
    func show(_ content: UUID)
    func save(_ capture: URL)
}

@MainActor
@Observable
package final class ToastCenter {
    package private(set) var toast: Toast?
    @ObservationIgnored package weak var host: (any ToastHost)?
    @ObservationIgnored package var isHovered = false
    @ObservationIgnored package var dismissed: () -> Void = {}
    @ObservationIgnored private var removal: Task<Void, Never>?

    package init() {}

    package func present(_ message: ToastMessage, at location: Toast.Location) {
        dismiss()
        let toast = Toast(message: message, location: location)
        self.toast = toast
        isHovered = false
        removal = Task { [weak self] in
            repeat {
                try? await Task.sleep(for: .seconds(message.visibilityDuration), tolerance: .zero)
            } while !Task.isCancelled && message.staysWhileHovered && self?.isHovered == true
            if !Task.isCancelled, self?.toast?.id == toast.id { self?.dismiss() }
        }
    }

    package func dismiss() {
        removal?.cancel()
        toast = nil
        dismissed()
    }

    package func dismiss(_ message: ToastMessage) {
        if toast?.message == message { dismiss() }
    }

    package func pressed(_ toast: Toast) {
        switch toast.message {
        case .tabUnarchived(let content, _), .itemsMoved(let content): host?.reveal(content)
        case .backgroundTabCreated(let content, _): host?.show(content)
        default: break
        }
    }

    package func editShortcut(of toast: Toast) {
        guard case .webContentConsumedHotkey(let identifier?, _, _) = toast.message else { return }
        dismiss()
        host?.editShortcut(identifier)
    }
}

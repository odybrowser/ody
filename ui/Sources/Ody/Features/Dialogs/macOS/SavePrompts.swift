import AppKit
import ODK

@MainActor
final class SavePrompts {
    private var declines: [ObjectIdentifier: () -> Void] = [:]

    func ask(_ request: PagePasswordSaveRequest, for url: URL?, on window: NSWindow?) {
        guard let window else { return request.respond(.cancel) }
        let key = ObjectIdentifier(request)
        declines[key] = { request.respond(.cancel) }
        DialogSheet.present(on: window) { [weak self] dismiss in
            SavePasswordDialog(host: url?.host(), offersNever: !request.isUpdate) { response in
                self?.declines[key] = nil
                request.respond(response)
                dismiss()
            }
        }
    }

    func ask(_ request: PageAutofillSaveRequest, address: Bool, on window: NSWindow?) {
        guard let window else { return request.respond(save: false) }
        let key = ObjectIdentifier(request)
        declines[key] = { request.respond(save: false) }
        DialogSheet.present(on: window) { [weak self] dismiss in
            SaveDialog(
                symbol: address ? "house.fill" : "creditcard.fill", symbolLabel: address ? "Home" : "Card",
                title: address ? "Save Address?" : "Save this card?",
                message: address
                    ? "Saved addresses will appear in auto-fill next time you order something."
                    : "That way, it can be auto-filled next time",
                cancelTitle: address ? "No Thanks" : "Not Now"
            ) { save in
                self?.declines[key] = nil
                request.respond(save: save)
                dismiss()
            }
        }
    }

    var count: Int { declines.count }

    func windowClosed() {
        let pending = declines.values
        declines = [:]
        pending.forEach { $0() }
    }
}

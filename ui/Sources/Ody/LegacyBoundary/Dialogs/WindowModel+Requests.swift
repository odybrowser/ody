import Foundation
import ODK
import OdyApplication
import OdyDomain

extension WindowModel {
    var dialog: PageDialog? {
        [peek, page].lazy.compactMap { $0.flatMap { self.requests.dialogs.newest(on: PageID($0.id)) } }.first
    }

    var permissionRequest: PagePermissionRequest? {
        features.permissionPrompt.waiting(on: frontPage.map { PageID($0.id) })
    }

    var promptedPermissionRequest: PagePermissionRequest? {
        features.permissionPrompt.shown(on: frontPage.map { PageID($0.id) })
    }

    var extensionRequest: PageExtensionRequest? {
        [peek, page].lazy.compactMap { $0.flatMap { self.requests.extensions.oldest(on: PageID($0.id)) } }.first
    }

    private var heldPages: [PageID] { (Array(pages.values) + Array(peeks.values)).map { PageID($0.id) } }

    var heldDialogs: [PageDialog] { heldPages.compactMap { requests.dialogs.newest(on: $0) } }

    var heldDialogCounts: [UUID: Int] {
        Dictionary(
            heldPages.map { ($0.rawValue, requests.dialogs.pending(on: $0).count) }.filter { $0.1 > 0 },
            uniquingKeysWith: { first, _ in first })
    }

    var heldPermissionCounts: [UUID: Int] {
        Dictionary(
            heldPages.map { ($0.rawValue, requests.permissions.pending(on: $0).count) }.filter { $0.1 > 0 },
            uniquingKeysWith: { first, _ in first })
    }

    func respond(to request: PagePermissionRequest, with response: PermissionResponse) {
        if features.permissionPrompt.answer(request) { request.respond(response) }
    }

    func permissionPromptClosed() {
        features.permissionPrompt.closed()?.respond(.dismiss)
    }

    func respond(to request: PageExtensionRequest, accepted: Bool) {
        requests.answer(request, accepting: accepted)
    }
}

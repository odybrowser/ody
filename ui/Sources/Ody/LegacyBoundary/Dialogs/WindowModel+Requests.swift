import Foundation
import ODK
import OdyApplication
import OdyDomain

extension WindowModel {
    var dialog: PageDialog? { features.shownDialog }

    var permissionRequest: PagePermissionRequest? { features.waitingPermissionRequest }

    var extensionRequest: PageExtensionRequest? { features.shownExtensionRequest }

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

}

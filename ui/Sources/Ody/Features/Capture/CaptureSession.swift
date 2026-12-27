import Foundation
import OdyIdentity

package struct CaptureSession: Sendable, Equatable {
    package let id: UUID
    package let page: PageID
    package let address: URL?

    package init(id: UUID = UUID(), page: PageID, address: URL?) {
        self.id = id
        self.page = page
        self.address = address
    }

    package func isCurrent(running: UUID?, frontPage: PageID?, address now: URL?) -> Bool {
        running == id && frontPage == page && now == address
    }
}

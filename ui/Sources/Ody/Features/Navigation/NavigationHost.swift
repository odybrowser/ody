import Foundation
import OdyIdentity

package enum AddressCopy: Hashable, Sendable { case plain, markdown, quote }

@MainActor
package protocol NavigationHost: AnyObject {
    var destination: (any NavigationTarget)? { get }
    var hasAddress: Bool { get }

    func canReturnToOpener(from page: PageID) -> Bool
    func returnToOpener(from page: PageID)
    func open(_ address: URL)
    func copyAddress(_ form: AddressCopy)
    func share(_ address: URL)
    func announceZoom(_ percent: Int, on page: PageID)
    func reloaded(_ page: PageID)
}

package enum AddressSharing {
    package static func allows(_ address: URL?) -> Bool {
        ["http", "https"].contains(address?.scheme) && address?.host() != "localhost"
    }
}

package enum AddressLabel {
    package static func text(_ address: URL) -> String {
        guard let host = address.host(), !host.isEmpty else { return address.absoluteString }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }
}

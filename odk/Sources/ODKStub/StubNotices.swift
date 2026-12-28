import Foundation
import ODK

@MainActor
struct StubNotices {
    private(set) var blocked: [BlockedPopup] = []
    private(set) var confirmations: [PageConfirmation] = []
    private var lastPopup: Int32 = 0
    private static var lastConfirmation: UInt64 = 0

    mutating func block(_ url: URL?) {
        lastPopup += 1
        blocked.append(BlockedPopup(id: lastPopup, url: url))
    }

    mutating func take(_ id: Int32) -> BlockedPopup? {
        guard let index = blocked.firstIndex(where: { $0.id == id }) else { return nil }
        return blocked.remove(at: index)
    }

    mutating func clearBlocked() {
        blocked = []
    }

    mutating func ask(for host: String, answered: @escaping @MainActor (UInt64) -> Void) {
        Self.lastConfirmation += 1
        let id = Self.lastConfirmation
        confirmations.append(
            PageConfirmation(
                id: id, kind: .incognitoConnection, message: "\(host) wants to communicate with the extension “Stub”",
                acceptLabel: "Allow", cancelLabel: "Deny"
            ) { _ in answered(id) })
    }

    mutating func end(_ id: UInt64) {
        guard let index = confirmations.firstIndex(where: { $0.id == id }) else { return }
        confirmations.remove(at: index).closed()
    }

    mutating func endAll() {
        for confirmation in confirmations { confirmation.closed() }
        confirmations = []
    }

    nonisolated static func requests(at url: URL?, isLoading: Bool) -> Int? {
        guard let host = url?.host() else { return nil }
        if host.hasPrefix("silent.") { return nil }
        return host.hasPrefix("fetching.") || isLoading ? 1 : 0
    }
}

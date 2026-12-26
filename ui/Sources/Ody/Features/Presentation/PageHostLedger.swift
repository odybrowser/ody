import OdyDomain

@MainActor
package final class PageHostLedger {
    private var claims: [PageID: [HostClaim]] = [:]
    private var restorers: [UInt64: () -> Void] = [:]
    private var lastTicket: UInt64 = 0

    package init() {}

    package var pages: [PageID: HostClaim] { claims.compactMapValues(\.last) }
    package var waiting: [HostClaim] { claims.values.flatMap { $0.dropLast() } }

    package func claim(_ request: PageHostRequest, restored: @escaping () -> Void = {}) -> HostClaim {
        lastTicket += 1
        let claim = HostClaim(
            ticket: lastTicket, page: request.page, window: request.window, pane: request.pane,
            generation: request.generation)
        var held = claims[request.page] ?? []
        let outranked = held.last.map {
            $0.window != nil && $0.window == claim.window && $0.generation > claim.generation
        }
        held.insert(claim, at: outranked == true ? held.count - 1 : held.count)
        claims[request.page] = held
        restorers[claim.ticket] = restored
        return claim
    }

    package func holder(of page: PageID) -> HostClaim? { claims[page]?.last }

    package func isCurrent(_ claim: HostClaim) -> Bool { holder(of: claim.page) == claim }

    package func isLive(_ claim: HostClaim) -> Bool { claims[claim.page]?.contains(claim) ?? false }

    @discardableResult
    package func relinquish(_ claim: HostClaim) -> HostRelease {
        guard var held = claims[claim.page], let place = held.firstIndex(of: claim) else { return .stale }
        let wasHolder = place == held.count - 1
        held.remove(at: place)
        claims[claim.page] = held.isEmpty ? nil : held
        restorers[claim.ticket] = nil
        guard wasHolder else { return .stale }
        guard let heir = held.last else { return .released }
        restorers[heir.ticket]?()
        return .restored
    }

    package func closed(_ page: PageID) {
        for claim in claims.removeValue(forKey: page) ?? [] { restorers[claim.ticket] = nil }
    }
}

import Observation
import OdyIdentity

@MainActor
@Observable
package final class PageRequests<Request: AnyObject> {
    private var pending: [PageID: [Request]] = [:]

    package init() {}

    package var counts: [PageID: Int] { pending.mapValues(\.count) }

    package func pending(on page: PageID) -> [Request] { pending[page] ?? [] }
    package func oldest(on page: PageID) -> Request? { pending[page]?.first }
    package func newest(on page: PageID) -> Request? { pending[page]?.last }

    package func holder(of request: Request) -> PageID? {
        pending.first { $0.value.contains { $0 === request } }?.key
    }

    package func ask(_ request: Request, on page: PageID) {
        guard holder(of: request) == nil else { return }
        pending[page, default: []].append(request)
    }

    @discardableResult
    package func take(_ request: Request) -> Bool {
        guard let page = holder(of: request) else { return false }
        pending[page]?.removeAll { $0 === request }
        if pending[page]?.isEmpty == true { pending[page] = nil }
        return true
    }

    @discardableResult
    package func end(_ page: PageID) -> [Request] {
        pending.removeValue(forKey: page) ?? []
    }
}

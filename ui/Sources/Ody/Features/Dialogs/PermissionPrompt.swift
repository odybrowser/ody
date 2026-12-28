import Observation
import OdyIdentity

@MainActor
@Observable
package final class PermissionPrompt<Request: AnyObject> {
    @ObservationIgnored private let requests: PageRequests<Request>
    private var answered: (page: PageID, request: Request)?

    package init(requests: PageRequests<Request>) {
        self.requests = requests
    }

    package func waiting(on page: PageID?) -> Request? {
        guard let page, answered?.page != page else { return nil }
        return requests.oldest(on: page)
    }

    package func shown(on page: PageID?) -> Request? { waiting(on: page) ?? answered?.request }

    package func answer(_ request: Request) -> Bool {
        guard answered?.request !== request, let page = requests.holder(of: request) else { return false }
        answered = (page, request)
        return true
    }

    package func closed() -> Request? {
        guard let answered else { return nil }
        self.answered = nil
        return requests.pending(on: answered.page).first { $0 !== answered.request }
    }
}

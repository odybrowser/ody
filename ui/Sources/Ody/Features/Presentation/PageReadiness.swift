import Observation
import OdyIdentity

@MainActor
@Observable
package final class PageReadiness {
    package static let placeholderLimit = Duration.seconds(3)

    package private(set) var coversPage = false
    @ObservationIgnored private var isReady: Bool?
    @ObservationIgnored private var timeout: Task<Void, Never>?

    package init() {}

    package func receive(_ ready: Bool) {
        guard ready != isReady else { return }
        isReady = ready
        timeout?.cancel()
        coversPage = !ready
        guard !ready else { return }
        timeout = Task { [weak self] in
            try? await Task.sleep(for: Self.placeholderLimit)
            if !Task.isCancelled { self?.coversPage = false }
        }
    }

    package func end() {
        timeout?.cancel()
    }
}

@MainActor
package final class PageReadinessBook {
    private var pages: [PageID: PageReadiness] = [:]

    package init() {}

    package func readiness(of page: PageID) -> PageReadiness? { pages[page] }

    package func receive(_ ready: Bool, from page: PageID) {
        let readiness = pages[page] ?? PageReadiness()
        pages[page] = readiness
        readiness.receive(ready)
    }

    package func closed(_ page: PageID) {
        pages.removeValue(forKey: page)?.end()
    }
}

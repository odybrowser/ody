import Foundation
import Observation

package struct VisitEntry: Identifiable, Equatable, Sendable {
    package let url: URL
    package let title: String
    package let visitedAt: Date?

    package init(url: URL, title: String, visitedAt: Date?) {
        self.url = url
        self.title = title
        self.visitedAt = visitedAt
    }

    package var id: URL { url }
}

@MainActor
package protocol LibraryHistory {
    var profile: UUID? { get }
    func visits(in profile: UUID, matching search: String, limit: Int) async -> [VisitEntry]
}

@MainActor
@Observable
package final class VisitHistory {
    package struct Query: Equatable, Sendable {
        package var profile: UUID?
        package var search: String
        package var period: HistoryPeriod?

        package init(profile: UUID?, search: String, period: HistoryPeriod?) {
            self.profile = profile
            self.search = search
            self.period = period
        }
    }

    package static let pageSize = 100

    package private(set) var visits: [VisitEntry]?
    package private(set) var openings = 0
    @ObservationIgnored private let history: any LibraryHistory
    @ObservationIgnored private var query: Query?
    @ObservationIgnored private var limit = VisitHistory.pageSize
    @ObservationIgnored private var isExhausted = false
    @ObservationIgnored private var isReading = false
    @ObservationIgnored private var generation = 0

    package init(history: any LibraryHistory) { self.history = history }

    package var profile: UUID? { history.profile }

    package func show(_ wanted: Query) async {
        if wanted.profile != query?.profile { visits = nil }
        query = wanted
        limit = Self.pageSize
        await read()
    }

    package func showMore() async {
        guard query != nil, !isExhausted, !isReading else { return }
        limit += Self.pageSize
        await read()
    }

    package func opened() { openings += 1 }

    package func end() {
        generation += 1
        isReading = false
        query = nil
        visits = nil
    }

    private func read() async {
        guard let query else { return }
        generation += 1
        let reading = generation
        guard let profile = query.profile else {
            isExhausted = true
            visits = []
            return
        }
        isReading = true
        let found = await history.visits(in: profile, matching: query.search, limit: limit)
        guard reading == generation else { return }
        isReading = false
        let start = query.period?.start(before: .now)
        var seen: Set<URL> = []
        let shown = found.filter { visit in
            guard seen.insert(visit.url).inserted else { return false }
            guard let start else { return true }
            return visit.visitedAt.map { $0 >= start } ?? false
        }
        isExhausted = found.count < limit || shown.count < seen.count
        visits = shown
    }
}

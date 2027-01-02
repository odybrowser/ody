import OdyApplication
import SwiftUI

struct VisitResults: View {
    let library: LibraryViewModel
    let filter: ArchiveFilter
    let icon: (URL) async -> NSImage?

    private struct Reading: Equatable {
        let query: VisitHistory.Query
        let opening: Int
    }

    var body: some View {
        let history = library.visits
        let query = VisitHistory.Query(profile: history.profile, search: filter.search, period: filter.period)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if let visits = history.visits {
                    let groups = filter.sort.groups(of: visits, date: \.visitedAt) { $0.url.absoluteString }
                    if groups.isEmpty {
                        if filter.search.isEmpty, filter.period == nil {
                            LibraryEmptyState(
                                symbol: "clock",
                                title: "No history yet",
                                message: "Pages you visit in this Profile show up here."
                            )
                        } else {
                            LibraryEmptyState(
                                symbol: "magnifyingglass",
                                title: "No matching pages",
                                message: "Try a different search or filter."
                            )
                        }
                    }
                    ForEach(Array(groups.enumerated()), id: \.element.id) { index, group in
                        LibraryGroupHeader(title: group.title, isFirst: index == 0)
                        ForEach(group.items) { visit in
                            VisitRow(visit: visit, loadIcon: icon) {
                                library.perform(.window(.openVisit(visit.url)))
                            }
                        }
                    }
                    Color.clear
                        .frame(height: 1)
                        .id(visits.count)
                        .onAppear { Task { await history.showMore() } }
                }
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 12)
        }
        .task(id: Reading(query: query, opening: history.openings)) { await history.show(query) }
    }
}

import OdyApplication
import SwiftUI

struct HistoryPage: View {
    let library: LibraryViewModel
    let favicon: (UUID) -> NSImage?
    let visitIcon: (URL) async -> NSImage?
    @State private var filter = ArchiveFilter()
    @State private var filtering = false

    var body: some View {
        let source = library.historySource
        VStack(spacing: 0) {
            if filtering {
                LibraryFilterHeader(title: "Filter \(source.title)") {
                    filtering = false
                }
                ViewThatFits(in: .vertical) {
                    chips
                    ScrollView { chips }
                }
            } else {
                LibrarySearchHeader(
                    prompt: "Search \(source.title)…", search: $filter.search,
                    hasFilters: filter.isNarrowed(showing: source)
                ) {
                    filtering = true
                }
            }
            switch source {
            case .history: VisitResults(library: library, filter: filter, icon: visitIcon)
            case .closedTabs: ArchiveResults(library: library, filter: filter, favicon: favicon)
            }
        }
    }

    private var chips: some View {
        HistoryFilterChips(
            filter: $filter, source: library.historySource, spaces: library.archiveSpaces
        ) {
            library.perform(.window(.setHistorySource($0)))
        }
    }
}

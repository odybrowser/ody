import OdyApplication
import SwiftUI

struct DownloadsPage: View {
    let library: LibraryViewModel
    @State private var filter = DownloadFilter()
    @State private var filtering = false

    var body: some View {
        Group {
            if filtering {
                LibraryFilterView(title: "Filter Downloads…") {
                    filtering = false
                } content: {
                    LibraryFilterSection(heading: "Profiles") {
                        ForEach(library.profiles) { profile in
                            let chosen = filter.profileID == profile.id
                            LibraryFilterChip(title: profile.name, selected: chosen) {
                                filter.profileID = chosen ? nil : profile.id
                            }
                        }
                    }
                }
            } else {
                VStack(spacing: 0) {
                    LibrarySearchHeader(
                        prompt: "Search Downloads…", search: $filter.search, hasFilters: filter.isNarrowed
                    ) {
                        filtering = true
                    }
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            if groups.isEmpty {
                                LibraryEmptyState(
                                    symbol: "arrow.down.circle",
                                    title: "Nothing here yet!",
                                    message: "Come back after you've found some cool stuff to save."
                                )
                            }
                            ForEach(Array(groups.enumerated()), id: \.element.title) { index, group in
                                LibrarySectionHeader(title: group.title, isFirst: index == 0)
                                ForEach(group.items) { DownloadRow(library: library, entry: $0) }
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.bottom, 12)
                    }
                }
            }
        }
        .onAppear { filter.excluded = library.downloads.gone }
    }

    private var groups: [DownloadGroup] { library.downloads.groups(matching: filter) }
}

import OdyApplication
import SwiftUI

struct ArchivePage: View {
    let library: LibraryViewModel
    let favicon: (UUID) -> NSImage?
    @State private var filter = ArchiveFilter()
    @State private var filtering = false

    var body: some View {
        if filtering {
            LibraryFilterView(title: "Filter Archived Tabs") {
                filtering = false
            } content: {
                LibraryFilterSection(heading: "How was the tab closed?") {
                    reasonChip("Auto-Closed", reason: .auto)
                    reasonChip("Manually Closed", reason: .manual)
                }
                LibraryFilterSection(heading: "Where was the tab?") {
                    sourceChip("Little Ody", source: .littleWindow)
                    ForEach(library.archiveSpaces) { space in
                        sourceChip(space.name, icon: space.icon, source: .space(space.id))
                    }
                }
            }
        } else {
            let groups = library.archiveGroups(matching: filter)
            VStack(spacing: 0) {
                LibrarySearchHeader(
                    prompt: "Search Archive…", search: $filter.search, hasFilters: filter.isNarrowed
                ) {
                    filtering = true
                }
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        if groups.isEmpty {
                            LibraryEmptyState(
                                symbol: "archivebox",
                                title: "Nothing here yet!",
                                message: "Hover your mouse over a tab and press the × to archive it."
                            )
                        }
                        ForEach(Array(groups.enumerated()), id: \.element.title) { index, group in
                            LibrarySectionHeader(title: group.title, isFirst: index == 0)
                            ForEach(group.entries) { entry in
                                ArchiveRow(entry: entry, icon: favicon(entry.id)) {
                                    library.perform(.window(.peekArchived(entry.id)))
                                } restore: {
                                    library.perform(.window(.restoreArchived(entry.id)))
                                } delete: {
                                    library.perform(.window(.deleteArchived(entry.id)))
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.bottom, 12)
                }
            }
        }
    }

    private func reasonChip(_ title: String, reason: ArchiveEntry.Reason) -> some View {
        LibraryFilterChip(title: title, selected: filter.reasons.contains(reason)) { filter.toggle(reason) }
    }

    private func sourceChip(_ title: String, icon: String? = nil, source: ArchiveFilter.Source) -> some View {
        LibraryFilterChip(title: title, icon: icon, selected: filter.sources.contains(source)) {
            filter.toggle(source)
        }
    }
}

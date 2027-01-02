import OdyApplication
import SwiftUI

struct HistoryFilterChips: View {
    @Binding var filter: ArchiveFilter
    let source: HistorySource
    let spaces: [ArchiveSpace]
    let choose: (HistorySource) -> Void

    var body: some View {
        LibraryFilterSections {
            LibraryFilterSection(heading: source == .history ? "When was it visited?" : "When was it closed?") {
                ForEach(HistoryPeriod.allCases, id: \.self) { period in
                    LibraryFilterChip(title: period.title, selected: filter.period == period) {
                        filter.toggle(period)
                    }
                }
            }
            LibraryFilterSection(heading: "Sort by") {
                ForEach(HistorySort.allCases, id: \.self) { sort in
                    LibraryFilterChip(title: sort.title, selected: filter.sort == sort) { filter.sort = sort }
                }
            }
            LibraryFilterSection(heading: "What to look through") {
                ForEach(HistorySource.allCases, id: \.self) { item in
                    LibraryFilterChip(title: item.chipTitle, selected: source == item) { choose(item) }
                }
            }
            if source == .closedTabs {
                LibraryFilterSection(heading: "How was the tab closed?") {
                    reasonChip("Auto-Closed", reason: .auto)
                    reasonChip("Manually Closed", reason: .manual)
                }
                LibraryFilterSection(heading: "Where was the tab?") {
                    sourceChip("Little Ody", source: .littleWindow)
                    ForEach(spaces) { space in
                        sourceChip(space.name, icon: space.icon, source: .space(space.id))
                    }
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

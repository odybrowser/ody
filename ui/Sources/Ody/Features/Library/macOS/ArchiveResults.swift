import OdyApplication
import SwiftUI

struct ArchiveResults: View {
    let library: LibraryViewModel
    let filter: ArchiveFilter
    let favicon: (UUID) -> NSImage?

    var body: some View {
        let groups = library.archiveGroups(matching: filter)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if groups.isEmpty {
                    if filter == ArchiveFilter() {
                        LibraryEmptyState(
                            symbol: "archivebox",
                            title: "Nothing here yet!",
                            message: "Hover your mouse over a tab and press the × to archive it."
                        )
                    } else {
                        LibraryEmptyState(
                            symbol: "magnifyingglass",
                            title: "No matching tabs",
                            message: "Try a different search or filter."
                        )
                    }
                }
                ForEach(Array(groups.enumerated()), id: \.element.id) { index, group in
                    LibraryGroupHeader(title: group.title, isFirst: index == 0)
                    ForEach(group.items) { entry in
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

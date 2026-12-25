import Foundation

package struct DownloadFilter: Equatable, Sendable {
    package var search = ""
    package var profileID: UUID?
    package var excluded: Set<DownloadItem.ID> = []

    package init() {}

    package var isNarrowed: Bool { profileID != nil }

    package func matches(_ item: DownloadItem) -> Bool {
        !excluded.contains(item.id) && (profileID == nil || item.context.profileID == profileID)
            && (search.isEmpty || item.name.localizedCaseInsensitiveContains(search))
    }
}

package struct DownloadGroup: Identifiable, Equatable, Sendable {
    package let title: String
    package var items: [DownloadItem]

    package var id: String { title }
}

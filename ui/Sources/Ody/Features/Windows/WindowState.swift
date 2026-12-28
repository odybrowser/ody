import Foundation
import Observation
import OdyDomain
import OdyIdentity

package struct WindowLocalState: Equatable, Sendable {
    package var expandedFolders: Set<FolderID> = []
    package var collapsedPinned: Set<SpaceID> = []
    package var recency: [ContentID: SavedWindow.Recency] = [:]

    package init() {}

    package init(_ window: SavedWindow) {
        expandedFolders = window.expandedFolders
        collapsedPinned = window.collapsedPinned
        recency = window.recency
    }
}

@MainActor
@Observable
package final class WindowState {
    package private(set) var local = WindowLocalState()
    package var editingFolder: FolderID?
    package var renaming: ItemID?
    package private(set) var reveals = 0
    package private(set) var managedReveal: (folder: FolderID, start: Date)?
    @ObservationIgnored package var saved: () -> Void = {}
    @ObservationIgnored private let records: WindowRecords

    package init(records: WindowRecords) {
        self.records = records
    }

    package func restore(_ state: WindowLocalState) {
        local = state
    }

    package func isExpanded(_ folder: FolderID) -> Bool { local.expandedFolders.contains(folder) }

    package func setExpanded(_ folder: FolderID, _ expanded: Bool) {
        let changed =
            expanded ? local.expandedFolders.insert(folder).inserted : local.expandedFolders.remove(folder) != nil
        if changed { saved() }
    }

    package func toggle(_ folder: FolderID) { setExpanded(folder, !isExpanded(folder)) }

    package func setAllExpanded(_ expanded: Bool, in space: SpaceID) {
        guard let store = records.store(owning: space) else { return }
        let folders = Set(store.records.descendants(of: .container(.pinned(space))).compactMap(\.folder))
        let before = local.expandedFolders
        if expanded { local.expandedFolders.formUnion(folders) } else { local.expandedFolders.subtract(folders) }
        if local.expandedFolders != before { saved() }
    }

    package func togglePinned(of space: SpaceID) {
        if local.collapsedPinned.remove(space) == nil { local.collapsedPinned.insert(space) }
        saved()
    }

    package func expandAncestors(of item: ItemID) {
        guard case .pinned(let space) = records.root(of: item) else { return }
        var changed = false
        for folder in records.folderPath(of: item) where local.expandedFolders.insert(folder).inserted {
            changed = true
        }
        if local.collapsedPinned.remove(space) != nil { changed = true }
        if changed { saved() }
    }

    package func inherit(from source: WindowState) {
        local.collapsedPinned = source.local.collapsedPinned
        local.expandedFolders = source.local.expandedFolders
        saved()
    }

    package func reveal() { reveals += 1 }

    package func revealManaged(_ folder: FolderID, for duration: Duration) {
        managedReveal = (folder, .now)
        Task { [weak self] in
            try? await Task.sleep(for: duration)
            if self?.managedReveal?.folder == folder { self?.managedReveal = nil }
        }
    }

    package func viewed(_ content: ContentID, at date: Date = .now) {
        local.recency[content, default: SavedWindow.Recency()].activeAt = date
        saved()
    }

    package func created(_ content: ContentID, at date: Date = .now) {
        local.recency[content, default: SavedWindow.Recency()].createdAt = date
        saved()
    }

    package func forgetCreation(of content: ContentID) {
        guard local.recency[content]?.createdAt != nil else { return }
        local.recency[content]?.createdAt = nil
        if local.recency[content]?.activeAt == nil { local.recency[content] = nil }
        saved()
    }

    package func activeAt(_ content: ContentID) -> Date? { local.recency[content]?.activeAt }

    package func prune(folders: (FolderID) -> Bool, contents: (ContentID) -> Bool) {
        let before = local
        local.expandedFolders = local.expandedFolders.filter(folders)
        local.recency = local.recency.filter { contents($0.key) }
        if let folder = editingFolder, !folders(folder) { editingFolder = nil }
        if local != before { saved() }
    }
}

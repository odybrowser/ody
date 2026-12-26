import Foundation
import OdyApplication

extension SidebarStore {
    var restoreData: RestoreDataSource {
        RestoreDataSource(
            points: { [unowned self] in
                backups.map { backup in
                    RestorePoint(
                        id: backup.url.path, date: backup.date, contents: (try? read(backup))?.restoreContents)
                }
            },
            current: { [unowned self] in RestoreContents.summary(tabs: state.tabCount, spaces: state.spaces.count) },
            restore: { [unowned self] point in
                guard let backup = backups.first(where: { $0.url.path == point.id }) else {
                    throw CocoaError(.fileNoSuchFile)
                }
                try restore(backup)
            })
    }
}

extension SidebarState {
    var restoreContents: RestoreContents {
        var lines: [String] = []
        func appendPinned(_ parentID: UUID, indent: String) {
            for childID in tree[parentID]?.childIDs ?? [] {
                guard let item = tree[childID] else { continue }
                switch item.kind {
                case .folder(let folder):
                    lines.append("\(indent)Folder: \(folder.displayTitle)")
                    appendPinned(folder.id, indent: indent + "    ")
                case .tab(let tab):
                    lines.append("\(indent)Pinned Tab: \(tab.displayTitle)")
                case .splitView:
                    for tab in tree.tabs(under: childID) {
                        lines.append("\(indent)Pinned Tab: \(tab.displayTitle)")
                    }
                case .container:
                    break
                }
            }
        }
        for space in spaces {
            lines.append(space.name)
            if let pinnedRootID = space.pinnedRootID { appendPinned(pinnedRootID, indent: "    ") }
            lines += tabs(in: space.id, pinned: false).map { "    Tab: \($0.displayTitle)" }
            lines.append("")
        }
        lines.append("Archive: \(RestoreContents.count(archive.count, "tab"))")
        return RestoreContents(tabs: tabCount, spaces: spaces.count, outline: lines.joined(separator: "\n"))
    }
}

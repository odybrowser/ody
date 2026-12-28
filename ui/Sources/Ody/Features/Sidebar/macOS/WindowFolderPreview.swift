import OdyApplication
import OdyDomain
import OdyIdentity
import SwiftUI

struct WindowFolderPreview: View {
    let scope: WindowScope
    let layout: WindowLayoutController
    let folder: Folder
    let anchor: CGRect

    var body: some View {
        FolderPreviewView(
            layout: layout, folder: folder.id.rawValue, title: folder.title.isEmpty ? "Untitled" : folder.title,
            rows: rows, anchor: anchor
        ) {
            scope.switching.select(ContentID($0))
        }
        .id(folder.id)
    }

    private var rows: [FolderPreviewRow] {
        guard let store = scope.records.store(holding: ItemID.folder(folder.id)) else { return [] }
        return store.records.tabs(under: .folder(folder.id)).compactMap(store.tab).compactMap { tab in
            guard let content = tab.contents.first else { return nil }
            let saved = content.title.isEmpty ? content.address?.host() ?? "Untitled" : content.title
            return FolderPreviewRow(
                id: content.id.rawValue, title: tab.isSplit ? saved : tab.customTitle ?? saved,
                address: content.address, viewedAt: tab.viewedAt, icon: tab.icon,
                favicon: scope.rows.favicon(of: content.id))
        }
    }
}

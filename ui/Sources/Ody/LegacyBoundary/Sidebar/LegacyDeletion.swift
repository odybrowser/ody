import Foundation

extension FolderDeletion {
    static func confirm(_ folder: SidebarFolder, in model: WindowModel) {
        confirm([folder.id], in: model)
    }

    static func confirm(_ ids: ArraySlice<UUID>, in model: WindowModel) {
        confirm(
            ids,
            with: Host(
                window: { [weak model] in model?.window },
                subject: { [weak model] id in
                    guard let model, let folder = model.state.tree.folder(id) else { return nil }
                    return Subject(
                        title: folder.displayTitle, isLive: folder.gitHub != nil,
                        isEmpty: model.state.tree[folder.id]?.childIDs.isEmpty ?? true)
                },
                delete: { [weak model] id in model?.deleteFolder(id) }))
    }
}

extension SpaceDeletion {
    static func confirm(_ space: SidebarSpace, in model: WindowModel) {
        confirm(named: space.name, asking: !model.state.tabs(in: space.id).isEmpty, on: model.window) {
            [weak model] in model?.deleteSpace(space.id)
        }
    }
}

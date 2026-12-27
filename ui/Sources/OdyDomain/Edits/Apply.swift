import Foundation

extension ContextRecords {
    package mutating func apply(_ edit: TabEdit) throws(EditRejection) {
        switch edit {
        case .expect(let expectations): try check(expectations)
        case .recognizeWindow(let window): windows.insert(window)
        case .retireWindow(let window): try retire(window)
        case .addSpace(let space): try add(space)
        case .removeSpace(let id): try removeSpace(id)
        case .renameSpace(let id, let name): try update(space: id) { $0.name = name }
        case .setSpaceIcon(let id, let icon): try update(space: id) { $0.icon = icon }
        case .setSpaceTheme(let id, let theme): try update(space: id) { $0.theme = theme }
        case .insertTab(let tab, let parent, let index): try insert(tab, into: parent, at: index)
        case .insertFolder(let folder, let parent, let index): try insert(folder, into: parent, at: index)
        case .moveItems(let items, let parent, let index): try move(items, to: parent, at: index)
        case .restoreItems(let places): try restore(places)
        case .removeItems(let items): try remove(items)
        case .join(let source, let target, let index, let orientation):
            try join(source, into: target, at: index, orientation: orientation)
        case .separate(let content, let tab): try separate(content, into: tab)
        case .moveContent(let content, let index): try moveContent(content, to: index)
        case .removeContent(let content): try removeContent(content)
        case .setLayout(let tab, let layout): try setLayout(layout, of: tab)
        case .replaceShared(let tab, let replacement, let key, let index):
            try replaceShared(tab, with: replacement, movingTo: key, at: index)
        case .reportPage(let content, let title, let address): try reportPage(content, title: title, address: address)
        case .setSavedAddress(let content, let address, let title):
            try update(content: content) {
                $0.address = address
                $0.title = title
            }
        case .setMute(let content, let mute): try update(content: content) { $0.mute = mute }
        case .linkSession(let content, let session): try update(content: content) { $0.session = session }
        case .renameTab(let tab, let title): try update(tab: tab) { $0.customTitle = Self.trimmed(title) }
        case .setTabIcon(let tab, let icon): try update(tab: tab) { $0.icon = icon }
        case .markViewed(let tab, let date): try update(tab: tab) { $0.viewedAt = date }
        case .renameFolder(let folder, let title): try renameFolder(folder, to: title)
        case .unnameFolder(let folder): try update(folder: folder) { $0.title = "" }
        case .setFolderIcon(let folder, let icon): try update(folder: folder) { $0.icon = icon }
        case .setFolderChoices(let folder, let choices): try setChoices(choices, of: folder)
        case .archive(let tabs, let reason, let date): try archive(tabs, reason, at: date)
        case .archiveContent(let content, let reason, let date): try archiveContent(content, reason, at: date)
        case .reopen(let closed, let fallback): try reopen(closed, fallback: fallback)
        case .reopenContent(let closed, let fallback, let window):
            try reopen(closed, fallback: fallback, from: window)
        case .restoreArchived(let entry, let tab, let key, let index):
            try restoreArchived(entry, as: tab, into: key, at: index)
        case .putArchive(let record): try putArchive(record)
        case .deleteArchived(let entry): try deleteArchived(entry)
        case .clearArchive: archive.removeAll()
        case .putTransfer(let record): try putTransfer(record)
        case .deleteTransfer(let id): try deleteTransfer(id)
        }
    }

    static func trimmed(_ title: String) -> String? {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? nil : title
    }
}

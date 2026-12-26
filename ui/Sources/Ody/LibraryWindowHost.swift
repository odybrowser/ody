import Foundation
import OdyApplication

@MainActor
final class LibraryWindowHost: LibraryHost, ArchiveReader {
    weak var model: WindowModel?
    private let archive: WindowArchive?

    init(archive: WindowArchive? = nil) {
        self.archive = archive
    }

    var reader: any ArchiveReader {
        if let archive { archive } else { self }
    }

    var sections: [LibrarySection] { model?.librarySections ?? [] }
    var flyoutSources: Set<FlyoutSource> { model?.home.flyoutSources ?? [] }

    var profiles: [LibraryProfile] {
        model?.profiles.map { LibraryProfile(id: $0.id, name: $0.name) } ?? []
    }

    var entries: [ArchiveEntry] { model?.state.archive.map(ArchiveEntry.init) ?? [] }

    var spaces: [ArchiveSpace] {
        model?.state.spaces.map { ArchiveSpace(id: $0.id, name: $0.name, icon: $0.icon) } ?? []
    }

    func perform(_ action: LibraryWindowAction) {
        guard let model else { return }
        switch action {
        case .show(let section): model.viewLibrary(section)
        case .exit: model.exitLibrary()
        case .openSource(let url): model.newTab(url)
        case .setFlyoutSource(let source, let shown):
            if shown { model.home.flyoutSources.insert(source) } else { model.home.flyoutSources.remove(source) }
        case .peekArchived(let id): if archive == nil { model.peekArchived(id) }
        case .restoreArchived(let id):
            if let archive { archive.restore(id) } else { model.restoreArchived(id) }
        case .deleteArchived(let id):
            if let archive { archive.delete(id) } else { model.deleteArchived(id) }
        }
    }

    func report(_ error: any Error) { model?.window?.presentError(error) }

    func previewClosed() { model?.focus.request(.previewClosed) }
}

extension ArchiveEntry {
    init(_ tab: SidebarArchivedTab) {
        let source: Source? =
            switch tab.source {
            case .space(let id): .space(id)
            case .standaloneSidebar: .standaloneSidebar
            case .littleArc: .littleWindow
            case nil: nil
            }
        self.init(
            id: tab.id, title: tab.displayTitle, address: tab.address, archivedAt: tab.archivedAt,
            reason: tab.reason == .auto ? .auto : .manual, source: source)
    }
}

extension CaptureLibrary: LibraryCaptures {}

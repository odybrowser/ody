import AppKit
import OdyApplication
import OdyDomain
import OdyIdentity
import OdyProfiles

@MainActor
final class StoreLibraryHost: LibraryHost {
    weak var scope: WindowScope?

    var sections: [LibrarySection] { scope?.library.sections ?? [] }
    var flyoutSources: Set<FlyoutSource> { scope?.app.home.flyoutSources ?? [] }

    var profiles: [LibraryProfile] {
        scope?.app.profiles.map { LibraryProfile(id: $0.id.rawValue, name: $0.name) } ?? []
    }

    func perform(_ action: LibraryWindowAction) {
        guard let scope else { return }
        switch action {
        case .show(let section): scope.library.view(section)
        case .exit: scope.library.exit()
        case .openSource(let url): scope.opening.newTab(url)
        case .setFlyoutSource(let source, let shown):
            if shown {
                scope.app.home.flyoutSources.insert(source)
            } else {
                scope.app.home.flyoutSources.remove(source)
            }
        case .peekArchived(let id): scope.peekActions.peekArchived(id)
        case .restoreArchived(let id): restore(id, in: scope)
        case .deleteArchived(let id): scope.archive.delete(id)
        }
    }

    private func restore(_ id: UUID, in scope: WindowScope) {
        let entry = ArchiveEntryID(id)
        let shown = scope.selection.shownSpace
        guard let store = scope.app.stores.regularStores.first(where: { $0.records.archive[id: entry] != nil }),
            let record = store.records.archive[id: entry]
        else { return }
        var origin: SpaceID?
        if case .space(let space) = record.origin, store.space(space) != nil { origin = space }
        let routed = scope.app.routedSpace(for: record.content.address, from: shown)
        let spaces = [routed, origin, shown, scope.app.firstSpace(of: store.context.profile)].compactMap { $0 }
        guard let list = spaces.lazy.compactMap({ store.ordinaryList(of: scope.id, showing: $0) }).first else {
            return
        }
        let content = record.content.id
        let tab = TabID(content.rawValue)
        guard (try? store.commit([.restoreArchived(entry, as: tab, into: list, at: 0)])) != nil else { return }
        scope.state.created(content)
        if scope.pages.live(content) == nil { _ = scope.pages.ensure(content) }
        scope.features.toasts.present(
            .tabUnarchived(content.rawValue, location: store.space(list.space)?.name ?? ""), at: .window)
    }

    func report(_ error: any Error) { scope?.window?.presentError(error) }

    func previewClosed() { scope?.features.focus.request(.previewClosed) }
}

extension CaptureLibrary: LibraryCaptures {}

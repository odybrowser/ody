import Foundation
import OdyDomain
import OdyIdentity

@MainActor
package final class ClosedWindows {
    package static let limit = 10

    private let application: ApplicationStore
    private let stores: ContextStores

    package init(application: ApplicationStore, stores: ContextStores) {
        self.application = application
        self.stores = stores
    }

    package var records: [ClosedWindow] { application.records.closed }

    package func capture(
        _ window: WindowID, kind: WindowKind, membership: WindowMembership, local: WindowLocalState? = nil
    ) {
        guard !kind.isPrivate, application.records.closedWindow(window) == nil else { return }
        let saved = saved(window, kind: kind, membership: membership, local: local)
        if application.records.windows[window] != saved { application.commit(.putWindow(saved)) }
    }

    package func forget(_ window: WindowID) {
        application.commit(.forgetWindow(window))
    }

    @discardableResult
    package func record(_ closed: ClosedWindowRecord) -> Bool {
        let window = saved(closed.window, kind: .regular, membership: closed.membership)
        guard application.commit([.putWindow(window), .closeWindow(closed.window, at: closed.closedAt)]) else {
            return false
        }
        for evicted in application.records.closed.dropLast(Self.limit) { evict(evicted.window.id) }
        return true
    }

    package func reopenLast() -> SavedWindow? {
        application.records.closed.last.flatMap { reopen($0.window.id) }
    }

    package func reopen(_ id: WindowID) -> SavedWindow? {
        guard var window = application.records.closedWindow(id)?.window else { return nil }
        window.selection = window.selection.filter { isValid($0.value, in: $0.key, of: id) }
        validate(&window)
        if let shown = window.shownSpace, stores.store(owning: shown)?.space(shown)?.isShared != true {
            window.shownSpace = nil
        }
        return application.commit(.reopenWindow(window)) ? window : nil
    }

    package func setAside(_ window: WindowID, at date: Date = .now) {
        guard let saved = application.records.windows[window] else { return }
        if saved.kind == .regular {
            guard application.commit(.closeWindow(window, at: date)) else { return }
            for evicted in application.records.closed.dropLast(Self.limit) { evict(evicted.window.id) }
        } else if retire(window) {
            application.commit(.forgetWindow(window))
        }
    }

    private func evict(_ window: WindowID) {
        if retire(window) { application.commit(.dropClosed(window)) }
    }

    private func retire(_ window: WindowID) -> Bool {
        for store in stores.regularStores where store.records.windows.contains(window) {
            let lists = store.records.membership.keys.filter { $0.container?.window == window }
            let tabs = lists.flatMap { store.records.tabs(under: $0) }
            guard (try? store.commit([.archive(tabs, .auto, at: .now), .retireWindow(window)])) != nil else {
                return false
            }
        }
        return true
    }

    private func saved(
        _ id: WindowID, kind: WindowKind, membership: WindowMembership, local: WindowLocalState? = nil
    ) -> SavedWindow {
        var window = SavedWindow(id: id, kind: kind, shownSpace: membership.shownSpace)
        let earlier = application.records.windows[id]
        window.expandedFolders = local?.expandedFolders ?? earlier?.expandedFolders ?? []
        window.collapsedPinned = local?.collapsedPinned ?? earlier?.collapsedPinned ?? []
        window.recency = local?.recency ?? earlier?.recency ?? [:]
        validate(&window)
        window.selection = (earlier?.selection ?? [:]).filter {
            isValid($0.value, in: $0.key, of: id)
        }
        for (space, content) in membership.selection {
            guard let store = stores.store(owning: space), !store.context.isPrivate else { continue }
            let tab = store.owner(of: content) ?? TabID(content.rawValue)
            let selected = SavedWindow.Selected(tab: tab, focus: store.owner(of: content) == nil ? nil : content)
            if isValid(selected, in: space, of: id) { window.selection[space] = selected }
        }
        return window
    }

    private func validate(_ window: inout SavedWindow) {
        let regular = stores.regularStores
        let id = window.id
        window.expandedFolders = window.expandedFolders.filter { folder in
            regular.contains { $0.folder(folder) != nil }
        }
        window.collapsedPinned = window.collapsedPinned.filter { space in
            regular.contains { $0.space(space)?.isShared == true }
        }
        window.recency = window.recency.filter { entry in
            regular.contains { store in
                store.owner(of: entry.key).flatMap(store.placement(of:)).map { $0.window ?? id == id } ?? false
            }
        }
    }

    private func isValid(_ selected: SavedWindow.Selected, in space: SpaceID, of window: WindowID) -> Bool {
        guard let store = stores.store(owning: space), !store.context.isPrivate,
            let tab = store.tab(selected.tab), let root = store.placement(of: selected.tab), root.space == space,
            root.window ?? window == window
        else { return false }
        return selected.focus.map { tab.contents[id: $0] != nil } ?? true
    }
}

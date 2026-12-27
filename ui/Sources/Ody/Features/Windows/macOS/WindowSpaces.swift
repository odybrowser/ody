import Foundation
import ODK
import OdyApplication
import OdyDomain
import OdyIdentity

@MainActor
struct WindowSpaces {
    let app: ApplicationScope

    var last: SpaceID? {
        let listed = app.stores.directory.references.map(\.space)
        return app.lastSpace.flatMap { listed.contains($0) ? $0 : nil } ?? listed.first
    }

    func place(
        _ window: WindowID, kind: WindowKind, isRestored: Bool, profile: ProfileID?, preferred: SpaceID?
    ) -> (kind: WindowKind, space: SpaceID)? {
        if kind != .regular {
            if let own = own(of: window, kind: kind) { return (kind, own) }
            if !isRestored {
                return make(for: window, kind: kind, profile: profile ?? ProfileID(BrowserProfile.initialID))
                    .map { (kind, $0) }
            }
        }
        recognize(window)
        let listed = app.stores.directory.references.map(\.space)
        return (preferred.flatMap { listed.contains($0) ? $0 : nil } ?? last).map { (.regular, $0) }
    }

    func recognize(_ window: WindowID) {
        for store in app.stores.regularStores where !store.records.windows.contains(window) {
            _ = try? store.commit(.recognizeWindow(window))
        }
    }

    private func own(of window: WindowID, kind: WindowKind) -> SpaceID? {
        app.stores.stores.values.lazy
            .filter { $0.context.isPrivate == (kind == .incognito) }
            .compactMap { $0.records.ownSpace(of: window) }.first
    }

    private func make(for window: WindowID, kind: WindowKind, profile: ProfileID) -> SpaceID? {
        let stores = app.stores
        switch kind {
        case .regular: return nil
        case .incognito:
            let space = Space(
                id: SpaceID(UUID()), name: "", theme: .incognito, scope: .window(window, .incognito))
            return (try? stores.openPrivate(profile: profile, window: window, space: space)) == nil ? nil : space.id
        case .standalone, .little:
            let space = Space(
                id: SpaceID(UUID()), name: "", scope: .window(window, kind == .little ? .little : .standalone))
            let context = ContextID(profile: profile, mode: .regular)
            guard let store = stores.store(context) ?? (try? app.storage.openContext(profile)) else { return nil }
            var edits: [TabEdit] = store.records.windows.contains(window) ? [] : [.recognizeWindow(window)]
            edits.append(.addSpace(space))
            return (try? store.commit(edits)) == nil ? nil : space.id
        }
    }
}

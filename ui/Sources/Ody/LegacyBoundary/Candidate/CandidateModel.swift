import Foundation
import OdyApplication
import OdyDomain

@MainActor
final class CandidateModel {
    let stores: ContextStores
    let issues: [LegacyConversionIssue]
    let audit: LegacyConversionAudit
    private(set) var windows: [WindowID: CandidateWindow] = [:]
    private var archives: [WindowID: WindowArchive] = [:]
    private var rehearsal: CandidateRehearsal?

    private init(stores: ContextStores, issues: [LegacyConversionIssue], audit: LegacyConversionAudit) {
        self.stores = stores
        self.issues = issues
        self.audit = audit
    }

    static func make(from legacy: SidebarStore) -> CandidateModel? {
        guard CandidateConfiguration.isRequested else { return nil }
        do {
            let conversion = try LegacyContextConverter(
                state: legacy.state, windows: legacy.savedWindows, sessions: legacy.sessionRestoration.lastSession
            ).convert()
            let stores = try ContextStores(conversion.records, directory: conversion.directory)
            let audit = LegacyConversionAudit(state: legacy.state, records: conversion.records)
            NSLog("Ody: candidate model active with %d contexts.", conversion.records.count)
            return CandidateModel(stores: stores, issues: conversion.issues, audit: audit)
        } catch {
            NSLog("Ody: candidate model not built: %@", "\(error)")
            return nil
        }
    }

    func archive(for window: UUID) -> WindowArchive {
        let archive = WindowArchive(window: WindowID(window), stores: stores)
        archives[WindowID(window)] = archive
        return archive
    }

    func attach(_ model: WindowModel, undo: UndoManager?) {
        let window = WindowID(model.id)
        recognize(model, as: window)
        let archive = archives.removeValue(forKey: window) ?? WindowArchive(window: window, stores: stores)
        let closed = ClosedTabs(window: window, stores: stores, undo: WindowUndoRegistrar(undo))
        let shown: () -> SpaceID? = { [weak model] in model.map { SpaceID($0.selectedSpaceID) } }
        closed.shownSpace = shown
        archive.shownSpace = shown
        archive.start()
        windows[window] = CandidateWindow(closed: closed, archive: archive, model: model, undo: undo)
    }

    func detach(_ id: UUID) {
        let window = WindowID(id)
        archives[window] = nil
        guard let attached = windows.removeValue(forKey: window) else { return }
        attached.archive.end()
        attached.closed.end()
        stores.closePrivate(window: window)
        for store in stores.regularStores
        where store.records.spaces.values.contains(where: { $0.owningWindow == window }) {
            _ = try? store.commit(.retireWindow(window))
        }
    }

    func rehearse(
        legacy: SidebarStore, opening open: @escaping (WindowStyle) -> WindowModel?,
        closing close: @escaping (UUID) -> Void
    ) {
        guard rehearsal == nil, let script = CandidateConfiguration.rehearsalScript else { return }
        let rehearsal = CandidateRehearsal(model: self, legacy: legacy, script: script, open: open, close: close)
        self.rehearsal = rehearsal
        Task { await rehearsal.run() }
    }

    private func recognize(_ model: WindowModel, as window: WindowID) {
        guard let surface = model.style.surface else {
            for store in stores.regularStores { _ = try? store.commit(.recognizeWindow(window)) }
            return
        }
        guard let legacy = model.space else { return }
        let space = Space(
            id: SpaceID(legacy.id), name: legacy.name, icon: legacy.icon, scope: .window(window, surface))
        let profile = ProfileID(legacy.profileID)
        do {
            if surface == .incognito {
                _ = try stores.openPrivate(profile: profile, window: window, space: space)
            } else if let store = stores.store(ContextID(profile: profile, mode: .regular)),
                store.space(space.id) == nil
            {
                try store.commit([.recognizeWindow(window), .addSpace(space)])
            }
        } catch {
            NSLog("Ody: candidate model could not take window %@: %@", model.id.uuidString, "\(error)")
        }
    }
}

import Foundation
import ODK
import OdyApplication
import OdyDomain
import OdyPersistence

@MainActor
final class CandidateModel {
    let storage: BrowserStorage
    private(set) var windows: [WindowID: CandidateWindow] = [:]
    private var archives: [WindowID: WindowArchive] = [:]

    var stores: ContextStores { storage.stores }

    private init(storage: BrowserStorage) {
        self.storage = storage
    }

    static func make(from legacy: SidebarStore, engine: any BrowserApplication) -> CandidateModel? {
        #if DEBUG
            guard let directory = CandidateConfiguration.dataDirectory else { return nil }
            if let fault = CandidateConfiguration.launchFault, let kind = FaultProbe.Kind(rawValue: fault.kind) {
                FaultProbe.shared.arm(fault.database, kind: kind, times: fault.times)
            }
            let opened = BrowserStorage.open(
                directory: directory, fallback: legacy.state, runtime: legacy.runtime, engine: engine,
                profiles: CandidateConfiguration.availableProfiles)
            CandidateConfiguration.write(opened.launch, named: "StorageLaunch.report.json")
            guard let storage = opened.storage else {
                NSLog("Ody: candidate model not built: %@", opened.launch.failure ?? "")
                return nil
            }
            NSLog("Ody: candidate model active with %d contexts.", storage.stores.stores.count)
            let model = CandidateModel(storage: storage)
            model.connect(to: legacy)
            return model
        #else
            return nil
        #endif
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
            storage.closedWindows.forget(window)
        }
    }

    private func connect(to legacy: SidebarStore) {
        let storage = storage
        storage.captureWindows = { [weak legacy] closed in
            for window in legacy?.windows ?? [] {
                closed.capture(window.windowID, kind: window.style.kind, membership: window.membership())
            }
        }
        storage.lastSpace = { [weak legacy] in legacy?.lastFocusedSpaceID.map(SpaceID.init) }
        legacy.restoreMatcher = storage.sessions
        legacy.storageCapture = { [weak storage] in storage?.capture() }
        legacy.blocksProfileDeletion = { [weak storage] in
            storage?.transfers.blocksDeletion(of: ProfileID($0)) ?? false
        }
        legacy.runtime.windowClosed = { [weak storage, weak runtime = legacy.runtime] record in
            guard let storage, runtime?.isShuttingDown == false, !storage.coordinator.isFrozen else { return }
            storage.closedWindows.record(record)
        }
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
            } else if let store = stores.store(ContextID(profile: profile, mode: .regular)) {
                var edits: [TabEdit] = []
                if !store.records.windows.contains(window) { edits.append(.recognizeWindow(window)) }
                if store.space(space.id) == nil { edits.append(.addSpace(space)) }
                if !edits.isEmpty { try store.commit(edits) }
            }
        } catch {
            NSLog("Ody: candidate model could not take window %@: %@", model.id.uuidString, "\(error)")
        }
    }
}

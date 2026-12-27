import Foundation
import ODK
import OdyApplication
import OdyDomain
import OdyPersistence

extension BrowserStorage {
    static func open(
        directory: URL, fallback: SidebarState, runtime: PageRuntime, engine: any BrowserApplication,
        profiles: Set<UUID>?
    ) -> (storage: BrowserStorage?, launch: StorageLaunch) {
        var launch = StorageLaunch()
        let layout = StorageLayout(dataDirectory: directory)
        do {
            let selection = try select(in: layout, directory: directory, fallback: fallback, launch: &launch)
            let listed = profiles ?? (engine.listsEveryProfile ? Set(engine.allProfiles()) : nil)
            let available = listed.map { Set(($0 + [BrowserProfile.initialID]).map(ProfileID.init)) }
            let generation = try OpenedGeneration.open(layout.generation(selection.generation), available: available)
            launch.generation = generation.id
            launch.origin = generation.manifest.origin.rawValue
            launch.quarantined = generation.quarantined
            if let last = try generation.application.lastImport() {
                launch.accounting = last.record.accounting
                launch.issues = last.record.issues
            }
            let storage = try BrowserStorage(layout: layout, generation: generation, runtime: runtime, launch: launch)
            guard storage.hasSpace || storage.seedFirstSpace() else {
                launch = storage.launch
                generation.close()
                throw StorageFault.missing("contexts")
            }
            storage.keepLaunchBackup()
            return (storage, storage.launch)
        } catch let failure as LegacyImportFailure {
            launch.outcome = "importRefused"
            launch.failure = "\(failure)"
        } catch let fault as StorageFault {
            launch.outcome = "disabled"
            launch.failure = fault == .missing("contexts") ? "noUsableContext" : fault.name
        } catch {
            launch.outcome = "disabled"
            launch.failure = "\(error)"
        }
        return (nil, launch)
    }

    private static func select(
        in layout: StorageLayout, directory: URL, fallback: SidebarState, launch: inout StorageLaunch
    ) throws -> StorageSelection {
        if let selection = try StorageSelection.read(layout) {
            PendingImport.clear(layout)
            return selection
        }
        PendingImport.settle(layout)
        guard layout.storedGenerations().isEmpty else { throw StorageFault.missing("selection.json") }
        try? FileManager.default.removeItem(at: layout.staging)
        let staged = try LegacyImporter(directory: directory, layout: layout).run(fallback: fallback)
        launch.imported = true
        launch.audit = staged.audit
        launch.fresh = !staged.contents.record.sources.contains { $0.name == "sidebar.json" && $0.bytes != nil }
        guard let selection = try StorageSelection.read(layout) else { throw StorageFault.missing("selection.json") }
        return selection
    }

    private var hasSpace: Bool { !stores.directory.references.isEmpty }

    private func seedFirstSpace() -> Bool {
        guard let store = try? openContext(ProfileID(BrowserProfile.initialID)),
            (try? stores.addSpace(Space(id: .fresh(), name: "Personal"), in: store.context)) != nil
        else { return false }
        launch.seededSpace = true
        return true
    }
}

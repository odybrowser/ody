import Foundation
import ODK
import OdyApplication
import OdyDomain
import OdyIdentity
import OdyPersistence

extension BrowserStorage {
    static func open(
        directory: URL, runtime: PageRuntime, engine: any BrowserApplication
    ) -> (storage: BrowserStorage?, launch: StorageLaunch) {
        var launch = StorageLaunch()
        let layout = StorageLayout(dataDirectory: directory)
        do {
            let selection = try select(in: layout, directory: directory, launch: &launch)
            let listed = engine.listsEveryProfile ? Set(engine.allProfiles()) : nil
            let available = listed.map { Set(($0 + [BrowserProfile.initialID]).map(ProfileID.init)) }
            let generation = try OpenedGeneration.open(layout.generation(selection.generation), available: available)
            launch.quarantined = generation.quarantined
            let storage = try BrowserStorage(layout: layout, generation: generation, runtime: runtime)
            guard storage.hasSpace || storage.seedFirstSpace() else {
                generation.close()
                throw StorageFault.missing("contexts")
            }
            storage.keepLaunchBackup()
            storage.settleSupersededGenerations()
            return (storage, launch)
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
        in layout: StorageLayout, directory: URL, launch: inout StorageLaunch
    ) throws -> StorageSelection {
        if let selection = try StorageSelection.read(layout) {
            PendingImport.clear(layout)
            return selection
        }
        PendingImport.settle(layout)
        guard layout.storedGenerations().isEmpty else { throw StorageFault.missing("selection.json") }
        try? FileManager.default.removeItem(at: layout.staging)
        if LegacySource.isPresent(in: directory) {
            _ = try LegacyImporter(directory: directory, layout: layout).run()
            launch.migrated = true
        } else {
            try FirstGeneration.write(to: layout)
            launch.fresh = true
        }
        guard let selection = try StorageSelection.read(layout) else { throw StorageFault.missing("selection.json") }
        return selection
    }

    private var hasSpace: Bool { !stores.directory.references.isEmpty }

    private func seedFirstSpace() -> Bool {
        guard let store = try? openContext(ProfileID(BrowserProfile.initialID)) else { return false }
        return (try? stores.addSpace(Space(id: .fresh(), name: FirstGeneration.name), in: store.context)) != nil
    }
}

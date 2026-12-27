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
            var selection = try StorageSelection.read(layout)
            if selection == nil {
                let staged = try LegacyImporter(directory: directory, layout: layout).run(fallback: fallback)
                launch.imported = true
                launch.audit = staged.audit
                launch.fresh = !staged.contents.record.sources.contains { $0.name == "sidebar.json" && $0.bytes != nil }
                selection = try StorageSelection.read(layout)
            }
            guard let selection else { throw StorageFault.missing("selection.json") }
            let listed = profiles ?? (engine.listsEveryProfile ? Set(engine.allProfiles()) : nil)
            let available = listed.map { Set(($0 + [SidebarProfile.defaultID]).map(ProfileID.init)) }
            let generation = try OpenedGeneration.open(layout.generation(selection.generation), available: available)
            launch.generation = generation.id
            launch.origin = generation.manifest.origin.rawValue
            launch.quarantined = generation.quarantined
            if let last = try generation.application.lastImport() {
                launch.accounting = last.record.accounting
                launch.issues = last.record.issues
            }
            let storage = try BrowserStorage(layout: layout, generation: generation, runtime: runtime, launch: launch)
            return (storage, storage.launch)
        } catch let failure as LegacyImportFailure {
            launch.outcome = "importRefused"
            launch.failure = "\(failure)"
        } catch let fault as StorageFault {
            launch.outcome = "disabled"
            launch.failure = fault.name
        } catch {
            launch.outcome = "disabled"
            launch.failure = "\(error)"
        }
        return (nil, launch)
    }
}

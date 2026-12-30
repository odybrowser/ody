import AppKit
import ODK
import OdyApplication

typealias BrowserImport = ImportSelection<ArcImport.History>

@MainActor
protocol ImportHost: AnyObject {
    var canWrite: Bool { get }
    var isQuitting: Bool { get }
    var sidebarProfiles: [UUID] { get }
    var importedSpaces: Set<String> { get }
    func space(of profile: UUID, preferring current: UUID?) -> UUID?
    func stage(_ placement: ImportPlacement, in window: UUID) throws -> UUID
    func writeStaged() throws
    func adoptStaged()
    func pin(_ nodes: [ImportedNode], titled title: String, in space: UUID, of profile: UUID) -> Bool
    func setSavedIcon(_ icon: NSImage, for tab: UUID)
    func profileCreated(_ id: UUID)
}

@MainActor
final class ImportController {
    let profiles: ImportProfiles
    let history: ImportHistory
    let engine: any BrowserApplication
    let defaultProfile: UUID
    weak var host: (any ImportHost)?
    var committed: () -> Void = {}

    init(profiles: ImportProfiles, history: ImportHistory, engine: any BrowserApplication, defaultProfile: UUID) {
        self.profiles = profiles
        self.history = history
        self.engine = engine
        self.defaultProfile = defaultProfile
    }

    var canImport: Bool { host?.canWrite ?? false }
    var importedSpaces: Set<String> { host?.importedSpaces ?? [] }

    func recover(adopted: Set<UUID>?, spaces: Set<UUID>) {
        profiles.recover(adopted: adopted)
        if let adopted { history.recover(profiles: adopted, spaces: spaces) }
    }

    func isAwaitingAdoption(_ profile: UUID) -> Bool {
        profiles.pending.contains(profile) && host?.sidebarProfiles.contains(profile) != true
    }

    var destinations: [ImportDestination] {
        var listed = engine.allProfiles().filter { !isAwaitingAdoption($0) }.map {
            ImportDestination(id: $0, name: engine.userVisibleName(of: $0) ?? "")
        }
        let known = Set(listed.map(\.id))
        for (index, id) in (host?.sidebarProfiles ?? []).enumerated() where !known.contains(id) {
            let isDefault = id == defaultProfile
            guard isDefault || !engine.listsEveryProfile else { continue }
            let name = engine.userVisibleName(of: id) ?? (isDefault ? "Personal" : "Profile \(index + 1)")
            listed.append(ImportDestination(id: id, name: name))
        }
        return listed
    }

    func accepts(_ destination: UUID) -> Bool { canImport && destinations.contains { $0.id == destination } }

    func commit(_ placement: ImportPlacement, history jobs: [ImportHistory.Job], in window: UUID) throws -> UUID {
        guard let host, host.canWrite else { throw ImportError.save }
        let first: UUID
        do {
            first = try host.stage(placement, in: window)
            try history.commit(jobs, firstSpace: first) { try host.writeStaged() }
        } catch {
            throw ImportError.save
        }
        host.adoptStaged()
        committed()
        do {
            try profiles.clear()
        } catch {
            NSLog("Ody could not clear the completed profile import: %@", "\(error)")
        }
        return first
    }

    func rollbackUnlessQuitting() throws {
        guard let host, !host.isQuitting else { return }
        do {
            try profiles.rollback(adopted: Set(host.sidebarProfiles))
        } catch {
            throw ImportError.cleanup
        }
    }
}

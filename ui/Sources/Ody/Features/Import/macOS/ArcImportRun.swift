import Foundation
import ODK
import OdyApplication

struct ArcImportResult {
    var firstSpace: UUID?
    var history: [ImportHistory.Job] = []
    var addedHistory = false
}

extension ImportController {
    func apply(_ selection: BrowserImport, in window: UUID) async throws -> ArcImportResult {
        guard canImport else { throw ImportError.save }
        guard !selection.selectedSpaces.isEmpty, selection.problem(existing: destinations) == nil else {
            throw ImportError.destination
        }
        let chosen = selection.selectedProfiles.map { (source: $0, id: $0.destination ?? UUID()) }
        let created = chosen.filter { $0.source.destination == nil }
        try profiles.reserve(created.map(\.id))
        do {
            for (profile, id) in created {
                guard await engine.createBrowserContext(id: id, userVisibleName: profile.trimmedName) else {
                    throw ImportError.profile
                }
            }
            var available = Set(engine.allProfiles() + [defaultProfile])
            if !engine.listsEveryProfile { available.formUnion(host?.sidebarProfiles ?? []) }
            guard chosen.allSatisfy({ available.contains($0.id) }),
                let placement = selection.placement(
                    destinations: Dictionary(uniqueKeysWithValues: chosen.map { ($0.source.id, $0.id) }))
            else { throw ImportError.destination }
            var result = ArcImportResult()
            if selection.includeHistory {
                for (profile, id) in chosen {
                    guard let source = profile.history else { continue }
                    result.history.append(.init(source: source, destination: id, name: profile.name))
                }
            }
            result.firstSpace = try commit(placement, history: result.history, in: window)
            for (_, id) in created { SiteSearchMigrations.seed(engine.browserContext(id: id)) }
            if let id = created.last?.id { host?.profileCreated(id) }
            return result
        } catch {
            try rollbackUnlessQuitting()
            throw error
        }
    }

    func importHistory(of previous: ArcImportResult) async -> ArcImportResult {
        var result = previous
        result.history = []
        for var job in previous.history {
            if accepts(job.destination), history.pending.contains(where: { $0.id == job.id }),
                let source = job.sourceProfile
            {
                job.categories.subtract(
                    await history.run(job.categories, from: source, to: job.destination, job: job, engine: engine)
                        .finished)
            }
            if job.categories.isEmpty { result.addedHistory = true } else { result.history.append(job) }
        }
        return result
    }
}

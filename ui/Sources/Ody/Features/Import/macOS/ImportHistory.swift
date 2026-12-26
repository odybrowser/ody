import Foundation
import ODK
import Observation
import OdyApplication

@MainActor
@Observable
final class ImportHistory {
    struct Job: Codable, Identifiable {
        var id = UUID()
        var source: ArcImport.History?
        var profile: ImportSourceProfile?
        let destination: UUID
        let name: String
        var categories: ImportCategories = [.recentHistory, .notRecentHistory]
        var awaitingSpace: UUID?

        var sourceProfile: ImportSourceProfile? {
            profile
                ?? source?.profile.map {
                    ImportSourceProfile(name: name, browser: .chrome, path: $0, supportedCategories: categories)
                }
        }
    }

    private let file: URL
    private(set) var pending: [Job] = []
    @ObservationIgnored var running = Set<UUID>()
    private var needsSave = false

    init(file: URL) { self.file = file }

    func recover(profiles: Set<UUID>, spaces: Set<UUID>) {
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        do {
            let saved = try JSONDecoder().decode([Job].self, from: Data(contentsOf: file))
            pending = saved.filter {
                ImportRecovery.survives(
                    destination: $0.destination, awaitingSpace: $0.awaitingSpace, profiles: profiles, spaces: spaces)
            }
            if saved.contains(where: { $0.awaitingSpace != nil }) || saved.count != pending.count {
                for index in pending.indices { pending[index].awaitingSpace = nil }
                needsSave = true
                flush()
            }
        } catch {
            NSLog("Ody could not recover an interrupted history import.")
        }
    }

    func commit(_ jobs: [Job], firstSpace: UUID, sidebar: () throws -> Void) throws {
        guard !jobs.isEmpty else { return try sidebar() }
        var staged = jobs
        for index in staged.indices { staged[index].awaitingSpace = firstSpace }
        let kept = kept(besides: jobs)
        try save(kept + staged)
        defer {
            needsSave = true
            flush()
        }
        try sidebar()
        pending = kept + jobs
    }

    func add(_ job: Job) throws {
        let kept = kept(besides: [job])
        try save(kept + [job])
        pending = kept + [job]
    }

    private func kept(besides jobs: [Job]) -> [Job] {
        pending.filter { old in
            !jobs.contains { new in
                guard let earlier = old.profile, let later = new.profile else { return false }
                return earlier.browser == later.browser && earlier.path == later.path
                    && old.destination == new.destination
            }
        }
    }

    func run(
        _ categories: ImportCategories, from source: ImportSourceProfile, to destination: UUID, job: Job?,
        engine: any BrowserApplication
    ) async -> (finished: ImportCategories, unreadable: ImportCategories) {
        var finished: ImportCategories = []
        var unreadable: ImportCategories = []
        var owed = job?.categories ?? []
        running.insert(destination)
        for await event in engine.browserContext(id: destination).importData(from: source, categories: categories) {
            guard case .categoryEnded(let category, let error) = event else { continue }
            if let error {
                let pattern = #/Safari [a-z]+ database is unreadable for the importer. Database path: (.*)/#
                if error.contains(pattern) || error == "To finish importing, close all Firefox windows." {
                    unreadable.formUnion(category)
                }
                continue
            }
            finished.formUnion(category)
            if let job, !owed.isDisjoint(with: category) {
                owed.subtract(category)
                keep(owed, of: job)
            }
        }
        running.remove(destination)
        return (finished, unreadable)
    }

    func flush() {
        guard needsSave else { return }
        needsSave = (try? save(pending)) == nil
    }

    func keep(_ categories: ImportCategories, of job: Job) {
        guard let index = pending.firstIndex(where: { $0.id == job.id }) else { return }
        pending[index].categories = categories
        if categories.isEmpty { pending.remove(at: index) }
        needsSave = true
        flush()
    }

    func remove(_ jobs: [Job]) throws {
        let ids = Set(jobs.map(\.id))
        let remaining = pending.filter { !ids.contains($0.id) }
        try save(remaining)
        pending = remaining
        needsSave = false
    }

    private func save(_ jobs: [Job]) throws {
        let manager = FileManager.default
        if jobs.isEmpty {
            if manager.fileExists(atPath: file.path) { try manager.removeItem(at: file) }
            return
        }
        try manager.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])
        try JSONEncoder().encode(jobs).write(to: file, options: .atomic)
    }
}

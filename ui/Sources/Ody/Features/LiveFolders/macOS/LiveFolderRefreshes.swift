import Foundation
import ODK
import OdyLiveFolders

@MainActor
protocol LiveFolderHost: AnyObject {
    var isQuitting: Bool { get }
    func liveFolder(_ id: UUID) -> LiveFolder?
    func isShown(_ id: UUID) -> Bool
    func shown(_ id: UUID) -> LiveFolderListing
    func apply(_ result: Result<LiveFolderRead, LiveFolderError>, to id: UUID, at now: Date)
}

@MainActor
final class LiveFolderRefreshes {
    private struct Job {
        let profileID: UUID
        let task: Task<Void, Never>
        var waitingToRetry = false
    }

    private struct Schedule {
        let profileID: UUID
        let interval: LiveFolderFetchInterval
        let task: Task<Void, Never>
    }

    private var jobs: [UUID: Job] = [:]
    private var schedules: [UUID: Schedule] = [:]
    private let engine: any BrowserApplication
    weak var host: (any LiveFolderHost)?

    init(engine: any BrowserApplication) { self.engine = engine }

    var running: [UUID: UUID] { jobs.mapValues(\.profileID) }

    func follow(_ folders: Set<UUID>) {
        for (id, job) in jobs where host?.liveFolder(id)?.profileID != job.profileID {
            job.task.cancel()
            jobs[id] = nil
        }
        for (id, schedule) in schedules {
            let live = folders.contains(id) ? host?.liveFolder(id) : nil
            guard live?.profileID != schedule.profileID || live?.fetchInterval != schedule.interval else { continue }
            schedule.task.cancel()
            schedules[id] = nil
        }
        for id in folders where schedules[id] == nil {
            guard let live = host?.liveFolder(id) else { continue }
            schedules[id] = Schedule(profileID: live.profileID, interval: live.fetchInterval, task: periodic(id))
        }
    }

    private func periodic(_ id: UUID) -> Task<Void, Never> {
        Task { [weak self, weak host] in
            let scheduled = Date.now
            var attempted: Date?
            while !Task.isCancelled, let host, let live = host.liveFolder(id) {
                let wait = live.fetchInterval.wait(
                    since: live.lastFetch, scheduled: scheduled, attempted: attempted, now: .now)
                if wait > 0 {
                    try? await Task.sleep(for: .seconds(wait))
                } else {
                    attempted = .now
                    if host.isShown(id) { self?.refresh(id, manual: false) }
                }
            }
            if !Task.isCancelled { self?.schedules[id] = nil }
        }
    }

    func refresh(_ id: UUID, manual: Bool) {
        guard let host, let live = host.liveFolder(id) else { return }
        if let job = jobs[id] {
            guard
                LiveFolderRefreshPolicy.replaces(
                    running: job.profileID, waitingToRetry: job.waitingToRetry, with: live.profileID, manual: manual)
            else { return }
            job.task.cancel()
        }
        let engine = engine
        let task = Task { [weak self, weak host] in
            let delay = LiveFolderRefreshPolicy.delay(since: live.lastFetch, manual: manual, now: .now)
            if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
            for attempt in 0...1 {
                guard let host, !Task.isCancelled, !host.isQuitting,
                    !LiveFolderRefreshPolicy.isStale(started: live, read: false, now: host.liveFolder(id))
                else { break }
                self?.jobs[id]?.waitingToRetry = false
                let result: Result<LiveFolderRead, LiveFolderError>
                do {
                    result = .success(
                        try await Self.read(live, shown: host.shown(id), in: engine.browserContext(id: live.profileID)))
                } catch {
                    result = .failure(error as? LiveFolderError ?? .unavailable)
                }
                guard !Task.isCancelled, !host.isQuitting,
                    !LiveFolderRefreshPolicy.isStale(started: live, read: true, now: host.liveFolder(id))
                else { break }
                host.apply(result, to: id, at: .now)
                guard case .failure(let error) = result,
                    LiveFolderRefreshPolicy.retries(
                        after: error, attempt: attempt,
                        persistentFailure: host.liveFolder(id)?.hasPersistentFailure != false)
                else { break }
                self?.jobs[id]?.waitingToRetry = true
                try? await Task.sleep(for: .seconds(LiveFolderRefreshPolicy.retryDelay))
            }
            if !Task.isCancelled { self?.jobs[id] = nil }
        }
        jobs[id] = Job(profileID: live.profileID, task: task)
    }

    private static func read(
        _ live: LiveFolder, shown: LiveFolderListing, in context: any BrowserContext
    ) async throws -> LiveFolderRead {
        switch live.source {
        case .gitHubPullRequests:
            LiveFolderRead(
                listing: .pullRequests(
                    try await GitHubPullRequests.fetch(live.enabledFilters, shown: shown.pullRequests, in: context)))
        case .gitHubIssues:
            LiveFolderRead(
                listing: .items(try await GitHubIssues.fetch(live.issueFilters, shown: shown.items, in: context)))
        case .feed: try await FeedReader.read(live, in: context)
        }
    }
}

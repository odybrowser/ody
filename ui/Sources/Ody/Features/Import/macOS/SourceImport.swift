import Foundation
import ODK
import OdyApplication
import OdyProfiles

extension ImportSource.Browser {
    var name: String {
        switch self {
        case .chrome: "Chrome"
        case .firefox: "Firefox"
        case .safari: "Safari"
        case .edge: "Edge"
        case .brave: "Brave"
        case .dia: "Dia"
        }
    }

    var appToQuit: String? {
        switch self {
        case .safari: "com.apple.Safari"
        case .firefox: "org.mozilla.firefox"
        case .chrome, .edge, .brave, .dia: nil
        }
    }
}

extension ImportSourceProfile {
    var label: String {
        browser == .firefox ? "Profile (\(name))" : accountName.isEmpty ? name : "\(name) (\(accountName))"
    }
}

struct SourceImport {
    enum Status { case allSucceeded, someSucceeded, allFailed }

    struct Result {
        let source: ImportSourceProfile
        let destination: UUID
        let space: UUID
        var failed: ImportCategories
        var unreadable: ImportCategories = []
        var folder = ""
        var bookmarks: [ImportedNode] = []

        var status: Status {
            failed.subtracting(unreadable).isEmpty
                ? .allSucceeded : failed == source.supportedCategories ? .allFailed : .someSucceeded
        }
    }

    let source: ImportSourceProfile
    var destination: UUID?
    var newName = ""

    var trimmedName: String { newName.trimmingCharacters(in: .whitespacesAndNewlines) }

    func problem(existing: [ImportDestination]) -> String? {
        if let destination {
            return existing.contains { $0.id == destination } ? nil : "Choose an available Profile."
        }
        guard ProfileNames.isValid(trimmedName) else { return "Enter a valid name for the new Profile." }
        return existing.contains { $0.name == trimmedName } ? "Give the new Profile a unique name." : nil
    }
}

extension ImportController {
    func apply(
        _ request: SourceImport, in window: UUID, currentSpace: UUID?, show: (UUID) -> Void
    ) async throws -> SourceImport.Result {
        guard canImport else { throw ImportError.save }
        guard request.problem(existing: destinations) == nil else { throw ImportError.destination }
        let source = request.source
        let id = request.destination ?? UUID()
        try profiles.reserve(request.destination == nil ? [id] : [])
        let categories = source.supportedCategories.intersection([.recentHistory, .notRecentHistory])
        let name = source.name.isEmpty ? source.browser.name : source.name
        let job =
            categories.isEmpty
            ? nil : ImportHistory.Job(profile: source, destination: id, name: name, categories: categories)
        let space: UUID
        do {
            if request.destination == nil {
                guard await engine.createBrowserContext(id: id, userVisibleName: request.trimmedName) else {
                    throw ImportError.profile
                }
            }
            if let existing = host?.space(of: id, preferring: currentSpace) {
                space = existing
                do { if let job { try history.add(job) } } catch { throw ImportError.save }
            } else {
                space = try commit(
                    ImportPlacement(spaces: [.init(profile: id)]), history: job.map { [$0] } ?? [], in: window)
            }
            if request.destination == nil {
                SiteSearchMigrations.seed(engine.browserContext(id: id))
                host?.profileCreated(id)
                show(space)
            }
        } catch {
            try rollbackUnlessQuitting()
            throw error
        }
        return await importing(
            SourceImport.Result(source: source, destination: id, space: space, failed: source.supportedCategories),
            job: job)
    }

    private func importing(_ previous: SourceImport.Result, job: ImportHistory.Job?) async -> SourceImport.Result {
        let context = engine.browserContext(id: previous.destination)
        if previous.failed.contains(.bookmarks) { context.clearBookmarks() }
        let (finished, unreadable) = await history.run(
            previous.failed, from: previous.source, to: previous.destination, job: job, engine: engine)
        var result = previous
        result.failed.subtract(finished)
        result.unreadable = unreadable
        if finished.contains(.bookmarks), let folder = await context.importedBookmarksTree().first(where: \.isFolder) {
            result.folder = folder.title
            result.bookmarks = folder.children.flatMap { ImportedNode.bookmarks($0, depth: 1) }
        }
        return result
    }

    func retry(_ previous: SourceImport.Result) async -> SourceImport.Result {
        guard accepts(previous.destination) else { return previous }
        let job = history.pending.first { $0.profile == previous.source && $0.destination == previous.destination }
        return await importing(previous, job: job)
    }

    func importPasswords(from file: URL, for result: SourceImport.Result) async -> PasswordsImportResult {
        guard accepts(result.destination) else { return .profileUnavailable }
        return await engine.browserContext(id: result.destination).importPasswords(from: file)
    }

    func pin(_ chosen: Set<UUID>, of result: SourceImport.Result) async -> Bool {
        let nodes = ImportedNode.pinned(result.bookmarks, chosen: chosen)
        guard !nodes.isEmpty else { return true }
        guard let host, host.pin(nodes, titled: result.folder, in: result.space, of: result.destination) else {
            return false
        }
        let context = engine.browserContext(id: result.destination)
        for (id, tab) in nodes.flatMap(\.tabs) {
            guard let icon = await context.favicon(forPageAt: tab.url) else { continue }
            host.setSavedIcon(icon, for: id)
        }
        return true
    }
}

extension ImportedNode {
    static func bookmarks(_ node: BookmarkTreeNode, depth: Int) -> [ImportedNode] {
        guard node.isFolder else {
            return node.url.flatMap { tab($0.absoluteString, title: node.title) }.map { [$0] } ?? []
        }
        let children = node.children.flatMap { bookmarks($0, depth: depth + 1) }
        guard depth < folderDepthLimit else { return children }
        return [ImportedNode(kind: .folder(title: node.title, icon: nil), children: children)]
    }
}

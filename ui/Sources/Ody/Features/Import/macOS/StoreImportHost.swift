import AppKit
import OdyApplication
import OdyDomain

@MainActor
final class StoreImportHost: ImportHost {
    weak var app: ApplicationScope?
    private var staged: (steps: [ImportStep], sources: [String: SpaceID])?

    var canWrite: Bool { app.map { !$0.storage.coordinator.isFrozen } ?? false }
    var isQuitting: Bool { app?.isQuitting ?? true }
    var sidebarProfiles: [UUID] { app?.stores.regularStores.map(\.context.profile.rawValue) ?? [] }

    var importedSpaces: Set<String> {
        guard let app else { return [] }
        return Set(ImportedSpacesPreferences.read().filter { app.isShared($0.value) }.keys)
    }

    func space(of profile: UUID, preferring current: UUID?) -> UUID? {
        let spaces =
            app?.stores.directory.references.filter { $0.context.profile.rawValue == profile }.map(\.space) ?? []
        return (spaces.first { $0.rawValue == current } ?? spaces.first)?.rawValue
    }

    func stage(_ placement: ImportPlacement) throws -> UUID {
        guard let app, let window = app.windows.regular.first?.id ?? app.windows.all.first?.id else {
            throw ImportError.save
        }
        let profiles = Set(placement.spaces.map(\.profile) + placement.profiles.map(\.destination))
        for profile in profiles where app.stores.store(ContextID(profile: ProfileID(profile), mode: .regular)) == nil {
            guard (try? app.storage.openContext(ProfileID(profile))) != nil else { throw ImportError.destination }
        }
        let steps = ImportTranslation(window: window, stores: app.stores).steps(for: placement)
        let added = steps.compactMap { step -> SpaceID? in
            if case .addSpace(let space, _) = step { space.id } else { nil }
        }
        guard let first = added.first else { throw ImportError.destination }
        let sources = zip(placement.spaces, added).compactMap { source, space in
            source.source.map { ($0, space) }
        }
        staged = (steps, Dictionary(sources, uniquingKeysWith: { first, _ in first }))
        return first.rawValue
    }

    func writeStaged() throws {
        guard let app, let staged else { throw ImportError.save }
        _ = try? app.storage.backup(reason: "import")
        do {
            try ImportTranslation.apply(staged.steps, to: app.stores)
        } catch {
            for case .addSpace(let space, _) in staged.steps { _ = try? app.stores.removeSpace(space.id) }
            throw ImportError.save
        }
        guard app.storage.coordinator.flush() else { throw ImportError.save }
    }

    func adoptStaged() {
        guard let staged else { return }
        ImportedSpacesPreferences.add(staged.sources)
        self.staged = nil
    }

    func pin(_ nodes: [ImportedNode], titled title: String, in space: UUID, of profile: UUID) -> Bool {
        guard let app else { return false }
        let spaces = app.stores.directory.references.filter { $0.context.profile.rawValue == profile }
        guard let reference = spaces.first(where: { $0.space.rawValue == space }) ?? spaces.first,
            let store = app.stores.store(reference.context)
        else { return false }
        let folder = Folder(id: FolderID(UUID()), title: title)
        let edits =
            [TabEdit.insertFolder(folder, into: .container(.pinned(reference.space)), at: 0)]
            + ImportTranslation.edits(placing: nodes, in: .folder(folder.id))
        return (try? store.commit(edits)) != nil
    }

    func setSavedIcon(_ icon: NSImage, for tab: UUID) { app?.favicons.set(icon, for: ContentID(tab)) }

    func profileCreated(_ id: UUID) { app?.didCreateProfile(ProfileID(id)) }
}

enum ImportedSpacesPreferences {
    private static let key = "importedSpaces"

    static func read() -> [String: SpaceID] {
        let stored = UserDefaults.standard.dictionary(forKey: key) as? [String: String] ?? [:]
        return stored.compactMapValues { UUID(uuidString: $0).map { SpaceID($0) } }
    }

    static func add(_ sources: [String: SpaceID]) {
        guard !sources.isEmpty else { return }
        let merged = read().merging(sources) { _, new in new }
        UserDefaults.standard.set(merged.mapValues(\.rawValue.uuidString), forKey: key)
    }
}

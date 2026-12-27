import Foundation
import OdyApplication
import OdyDomain
import OdyIdentity

package struct ContextQuarantine: Hashable, Sendable, Codable {
    package let profile: ProfileID
    package let reason: String
    package let detail: String
}

package struct OpenedContext: Sendable {
    package let database: ContextDatabase
    package let records: ContextRecords
    package let revision: Revision
}

package struct OpenedGeneration: Sendable {
    package let manifest: GenerationManifest
    package let files: GenerationFiles
    package let application: ApplicationDatabase
    package let applicationRecords: ApplicationRecords
    package let applicationRevision: Revision
    package let contexts: [OpenedContext]
    package let quarantined: [ContextQuarantine]

    package var id: UUID { manifest.id }

    package static func open(
        _ files: GenerationFiles, available: Set<ProfileID>? = nil, readonly: Bool = false
    ) throws -> OpenedGeneration {
        let manifest = try GenerationManifest.read(files)
        let application = try ApplicationDatabase.open(at: files.application, readonly: readonly)
        let loaded = try application.load()
        var contexts: [OpenedContext] = []
        var quarantined: [ContextQuarantine] = []
        for profile in files.profiles() {
            guard available?.contains(profile) ?? true else {
                quarantined.append(ContextQuarantine(profile: profile, reason: "missingProfile", detail: ""))
                continue
            }
            do {
                let database = try ContextDatabase.open(
                    at: files.context(profile), expecting: profile, readonly: readonly)
                let context = try database.load()
                contexts.append(OpenedContext(database: database, records: context.records, revision: context.revision))
            } catch {
                let fault = StorageFault(reading: error)
                quarantined.append(ContextQuarantine(profile: profile, reason: fault.name, detail: "\(fault)"))
            }
        }
        return OpenedGeneration(
            manifest: manifest, files: files, application: application, applicationRecords: loaded.records,
            applicationRevision: loaded.revision, contexts: contexts, quarantined: quarantined)
    }

    package func makeContext(_ context: ContextID) throws -> ContextDatabase {
        try ContextDatabase.create(at: files.context(context.profile), context: context)
    }

    package func removeContext(_ context: ContextID) {
        let path = files.context(context.profile).path
        for suffix in ["", "-wal", "-shm"] { try? FileManager.default.removeItem(atPath: path + suffix) }
    }

    package func close() {
        try? application.close()
        for context in contexts { try? context.database.close() }
    }
}

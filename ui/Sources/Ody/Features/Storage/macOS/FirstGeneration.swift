import Foundation
import ODK
import OdyApplication
import OdyDomain
import OdyIdentity
import OdyPersistence

enum FirstGeneration {
    static let name = "Personal"
    static let address = URL(string: "https://www.wikipedia.org/")

    static func write(to layout: StorageLayout, now: Date = .now) throws {
        let context = ContextID(profile: ProfileID(BrowserProfile.initialID), mode: .regular)
        let space = Space(id: .fresh(), name: name)
        let window = WindowID(UUID())
        let page = UUID()
        let tab = Tab(
            id: TabID(page), contents: [Content(id: ContentID(page), address: address)], createdAt: now, viewedAt: now)
        var records = ContextRecords(context: context)
        for edit: TabEdit in [
            .addSpace(space), .recognizeWindow(window),
            .insertTab(tab, into: .container(.ordinary(space.id, window)), at: nil),
        ] {
            try records.apply(edit)
        }
        let application = ApplicationRecords(
            directory: [SpaceReference(context: context, space: space.id)],
            windows: [SavedWindow(id: window, kind: .regular, shownSpace: space.id)], closed: [], lastSpace: space.id,
            sessionGeneration: 0)
        let staging = try GenerationStaging(layout: layout, origin: .firstLaunch)
        do {
            let database = try ContextDatabase.create(at: staging.files.context(context.profile), context: context)
            let changes = RecordChanges(from: ContextRecords(context: context), to: records)
            try database.write(ContextBatch(revisions: 1...1, mutations: changes.mutations))
            try database.close()
            let stored = try ApplicationDatabase.create(at: staging.files.application)
            try stored.write(
                ApplicationBatch(revisions: 1...1, mutations: ApplicationRecords().mutations(to: application)))
            try stored.close()
            try PendingImport(generation: staging.id).write(to: layout)
            _ = try staging.commit()
            try StorageSelection(generation: staging.id, selectedAt: now).write(to: layout)
            PendingImport.clear(layout)
        } catch {
            staging.discard()
            throw error
        }
    }
}

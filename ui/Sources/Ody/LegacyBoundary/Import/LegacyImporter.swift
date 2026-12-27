import Foundation
import OdyApplication
import OdyDomain
import OdyPersistence

@MainActor
struct LegacyImporter {
    static let version = 1

    struct Staged {
        let staging: GenerationStaging
        let contents: LegacyImportContents
        let audit: LegacyImportAudit
    }

    let directory: URL
    let layout: StorageLayout
    var sidebar: URL?

    func run(fallback: SidebarState, now: Date = .now) throws -> Staged {
        let staged = try stage(fallback: fallback, now: now)
        guard staged.audit.failures.isEmpty else {
            staged.staging.discard()
            throw LegacyImportFailure.audit(staged.audit.failures)
        }
        try PendingImport(generation: staged.staging.id).write(to: layout)
        _ = try staged.staging.commit()
        try StorageSelection(generation: staged.staging.id, selectedAt: now).write(to: layout)
        PendingImport.clear(layout)
        return staged
    }

    func stage(fallback: SidebarState, now: Date = .now) throws -> Staged {
        let source = try LegacySource.read(directory: directory, fallback: fallback, sidebar: sidebar)
        let planner = LegacyImportPlanner(source)
        let plan: LegacyImportPlan
        do throws(InvariantViolation) {
            plan = try planner.plan()
        } catch {
            throw LegacyImportFailure.plan("\(error.rule.rawValue) \(error.subject)")
        }
        let accounting = LegacyImportAccounting.counts(source, planner: planner, plan: plan)
        var issues = plan.issues.map { "\($0)" }
        if let sidebar { issues.append("sidebarFrom(\(sidebar.lastPathComponent))") }
        if source.sessionsUnreadable { issues.append("sessionsUnreadable") }
        if source.windowsUnreadable { issues.append("windowsUnreadable") }
        let contents = LegacyImportContents(
            record: LegacyImportRecord(
                importerVersion: Self.version, importedAt: now, sources: source.files, accounting: accounting,
                issues: issues),
            mappings: Array(Set(plan.mappings)).sorted { Self.order($0).lexicographicallyPrecedes(Self.order($1)) },
            attributes: plan.attributes.sorted { ($0.source.uuidString, $0.name) < ($1.source.uuidString, $1.name) },
            unplaced: Array(Set(plan.unplaced)).sorted {
                ($0.source.uuidString, $0.kind) < ($1.source.uuidString, $1.kind)
            })
        let application = applicationRecords(for: plan, at: now)
        let staging = try GenerationStaging(layout: layout, origin: .legacyImport)
        do {
            try write(plan, application, contents, to: staging.files)
            var audit = LegacyImportAudit(state: source.state, records: plan.records)
            audit.imbalances = LegacyImportAccounting.imbalances(in: accounting)
            audit.storage = try differences(of: plan, application, contents, in: staging.files)
            if LegacySource.digests(in: directory) != source.files { audit.storage.append("source files changed") }
            return Staged(staging: staging, contents: contents, audit: audit)
        } catch {
            staging.discard()
            throw error
        }
    }

    private func applicationRecords(for plan: LegacyImportPlan, at date: Date) -> ApplicationRecords {
        let recoverable = WindowID(DerivedIdentifier.recoverableWindow)
        var closed: [ClosedWindow] = []
        if let holder = plan.records.first(where: { $0.windows.contains(recoverable) }) {
            let space = holder.membership.keys.compactMap(\.container).first { $0.window == recoverable }?.space
            closed.append(
                ClosedWindow(window: SavedWindow(id: recoverable, kind: .regular, shownSpace: space), closedAt: date))
        }
        return ApplicationRecords(
            directory: plan.directory, windows: plan.windows, closed: closed, lastSpace: plan.lastSpace,
            sessionGeneration: 0)
    }

    private func write(
        _ plan: LegacyImportPlan, _ application: ApplicationRecords, _ contents: LegacyImportContents,
        to files: GenerationFiles
    ) throws {
        for records in plan.records {
            let database = try ContextDatabase.create(
                at: files.context(records.context.profile), context: records.context)
            let changes = RecordChanges(from: ContextRecords(context: records.context), to: records)
            try database.write(ContextBatch(revisions: 1...1, mutations: changes.mutations))
            try database.close()
        }
        let database = try ApplicationDatabase.create(at: files.application)
        try database.write(
            ApplicationBatch(revisions: 1...1, mutations: ApplicationRecords().mutations(to: application)))
        try database.recordImport(contents)
        try database.close()
    }

    private func differences(
        of plan: LegacyImportPlan, _ application: ApplicationRecords, _ contents: LegacyImportContents,
        in files: GenerationFiles
    ) throws -> [String] {
        let opened = try OpenedGeneration.open(files, readonly: true)
        defer { opened.close() }
        var differences = opened.quarantined.map { "context \($0.profile) \($0.reason)" }
        for records in plan.records
        where opened.contexts.first(where: { $0.records.context == records.context })?.records != records {
            differences.append("context \(records.context.profile) differs after writing")
        }
        if opened.contexts.count != plan.records.count { differences.append("context count") }
        if opened.applicationRecords != application { differences.append("application records differ after writing") }
        if try opened.application.lastImport() != contents { differences.append("import records differ after writing") }
        return differences
    }

    private static func order(_ mapping: LegacyMapping) -> [String] {
        [mapping.sourceKind, mapping.source.uuidString, mapping.scope?.uuidString ?? "", mapping.targetKind]
    }
}

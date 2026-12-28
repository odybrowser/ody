import Foundation
import ODK
import OdyApplication
import OdyDomain
import OdyIdentity
import OdyPersistence

struct LegacyImportPlan {
    var records: [ContextRecords] = []
    var directory: [SpaceReference] = []
    var windows: [SavedWindow] = []
    var lastSpace: SpaceID?
    var issues: [LegacyImportIssue] = []
    var mappings: [LegacyMapping] = []
    var attributes: [LegacyAttribute] = []
    var unplaced: [LegacyUnplaced] = []
    var carriedSessions: [LegacySessionKey: UUID] = [:]
}

struct LegacyImportPlanner {
    let state: LegacySidebar
    let windows: [LegacyWindowRecord]
    let sessions: [LegacySessionKey: Int32]
    let lastFocusedSpace: UUID?
    let sidebarPreferences: SidebarViewPreferences?
    let tabs: LegacyTabConverter

    init(_ source: LegacySource) {
        state = source.state
        windows = source.windows?.windows ?? []
        sessions = source.sessions
        lastFocusedSpace = source.windows?.lastFocusedSpaceID
        sidebarPreferences = source.windows?.sidebarViewPreferences
        tabs = LegacyTabConverter(
            state: state,
            createdDates: windows.reduce(into: [:]) { dates, window in
                dates.merge(window.createdDates) { min($0, $1) }
            })
    }

    func plan() throws(InvariantViolation) -> LegacyImportPlan {
        var plan = LegacyImportPlan()
        let owners = archiveOwners(issues: &plan.issues)
        for profile in profiles {
            var builder = LegacyContextBuilder(
                context: ContextID(profile: ProfileID(profile), mode: .regular), source: self)
            builder.addShared(state.spaces.filter { $0.profileID == profile })
            for (window, space, surface) in windowSpaces where space.profileID == profile {
                builder.addWindowSpace(space, window: window, surface: surface)
            }
            for entry in state.archive where owners[entry.id] == profile { builder.addArchive(entry) }
            plan.records.append(try builder.records())
            plan.issues += builder.issues
            plan.mappings += builder.mappings
            plan.attributes += builder.attributes
            plan.unplaced += builder.unplaced
            plan.carriedSessions.merge(builder.carriedSessions) { first, _ in first }
            plan.mappings.append(
                LegacyMapping(
                    sourceKind: "profile", source: profile, targetKind: "context", target: profile, profile: profile,
                    disposition: "retained"))
        }
        plan.directory = state.spaces.map {
            SpaceReference(context: ContextID(profile: ProfileID($0.profileID), mode: .regular), space: SpaceID($0.id))
        }
        plan.lastSpace = lastFocusedSpace.flatMap { id in state.isGlobal(id) ? SpaceID(id) : nil }
        addWindows(to: &plan)
        addSessions(to: &plan)
        return plan
    }

    var profiles: [UUID] {
        let known = state.profiles.map(\.id) + state.spaces.map(\.profileID)
        let others = state.containers.values.map(\.profileID).sorted { $0.uuidString < $1.uuidString }
        var seen: Set<UUID> = []
        return (known + others).filter { seen.insert($0).inserted }
    }

    var windowSpaces: [(UUID, LegacySpace, Space.Surface)] {
        state.containers.compactMap { type, space -> (UUID, LegacySpace, Space.Surface)? in
            switch type {
            case .standalone(let window): (window, space, .standalone)
            case .littleBrowser(let window): (window, space, .little)
            case .incognito: nil
            }
        }
        .sorted { $0.0.uuidString < $1.0.uuidString }
    }

    private func archiveOwners(issues: inout [LegacyImportIssue]) -> [UUID: UUID] {
        let fallback = profiles.first { $0 == BrowserProfile.initialID } ?? profiles.first
        var owners: [UUID: UUID] = [:]
        for entry in state.archive {
            let space = entry.spaceID.flatMap { id in state.spaces.first { $0.id == id } }
            if entry.spaceID != nil, space == nil { issues.append(.archiveWithoutSpace(entry.id)) }
            owners[entry.id] = space?.profileID ?? fallback
        }
        return owners
    }

    private func addSessions(to plan: inout LegacyImportPlan) {
        for key in sessions.keys.sorted(by: {
            ($0.itemId.uuidString, $0.browser.windowID.uuidString) < (
                $1.itemId.uuidString, $1.browser.windowID.uuidString
            )
        }) {
            plan.mappings.append(
                LegacyMapping(
                    sourceKind: "session", source: key.itemId, scope: key.browser.windowID,
                    targetKind: plan.carriedSessions[key] == nil ? "none" : "content",
                    target: plan.carriedSessions[key] ?? key.itemId,
                    profile: key.browser.contextID,
                    disposition: plan.carriedSessions[key] == nil ? "dropped" : "carried"))
        }
    }
}

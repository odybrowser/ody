import Foundation
import OdyApplication
import OdyDomain

struct LegacyConversion {
    var records: [ContextRecords]
    var directory: [SpaceReference]
    var issues: [LegacyConversionIssue]
}

struct LegacyContextConverter {
    let state: SidebarState
    let windows: [WindowRecord]
    let sessions: [SessionRestorationClient.Key: Int32]
    let tabs: LegacyTabConverter

    init(
        state: SidebarState, windows: [WindowRecord] = [], sessions: [SessionRestorationClient.Key: Int32] = [:]
    ) {
        self.state = state
        self.windows = windows
        self.sessions = sessions
        tabs = LegacyTabConverter(
            state: state,
            createdDates: windows.reduce(into: [:]) { dates, window in
                dates.merge(window.createdDates) { min($0, $1) }
            })
    }

    func convert() throws(InvariantViolation) -> LegacyConversion {
        var result = LegacyConversion(records: [], directory: [], issues: [])
        let owners = archiveOwners(issues: &result.issues)
        for profile in profiles {
            var builder = LegacyContextBuilder(
                context: ContextID(profile: ProfileID(profile), mode: .regular), source: self)
            builder.addShared(state.spaces.filter { $0.profileID == profile })
            for (window, space, surface) in windowSpaces where space.profileID == profile && surface != .incognito {
                builder.addWindowSpace(space, window: window, surface: surface)
            }
            for entry in state.archive where owners[entry.id] == profile { builder.addArchive(entry) }
            result.records.append(try builder.records())
            result.issues += builder.issues
        }
        for profile in profiles {
            let incognito = windowSpaces.filter { $0.1.profileID == profile && $0.2 == .incognito }
            guard !incognito.isEmpty else { continue }
            var builder = LegacyContextBuilder(
                context: ContextID(profile: ProfileID(profile), mode: .incognito), source: self)
            for (window, space, surface) in incognito {
                builder.addWindowSpace(space, window: window, surface: surface)
            }
            result.records.append(try builder.records())
            result.issues += builder.issues
        }
        result.directory = state.spaces.map {
            SpaceReference(context: ContextID(profile: ProfileID($0.profileID), mode: .regular), space: SpaceID($0.id))
        }
        return result
    }

    private var profiles: [UUID] {
        let known = state.profiles.map(\.id) + state.spaces.map(\.profileID)
        let others = state.containers.values.map(\.profileID).sorted { $0.uuidString < $1.uuidString }
        var seen: Set<UUID> = []
        return (known + others).filter { seen.insert($0).inserted }
    }

    private var windowSpaces: [(UUID, SidebarSpace, Space.Surface)] {
        state.containers.map { type, space in
            switch type {
            case .standalone(let window): (window, space, Space.Surface.standalone)
            case .littleBrowser(let window): (window, space, Space.Surface.little)
            case .incognito(let window): (window, space, Space.Surface.incognito)
            }
        }
        .sorted { $0.0.uuidString < $1.0.uuidString }
    }

    private func archiveOwners(issues: inout [LegacyConversionIssue]) -> [UUID: UUID] {
        let fallback = profiles.first { $0 == SidebarProfile.defaultID } ?? profiles.first
        var owners: [UUID: UUID] = [:]
        for entry in state.archive {
            let space = entry.spaceID.flatMap { id in state.spaces.first { $0.id == id } }
            if entry.spaceID != nil, space == nil { issues.append(.archiveWithoutSpace(entry.id)) }
            owners[entry.id] = space?.profileID ?? fallback
        }
        return owners
    }
}

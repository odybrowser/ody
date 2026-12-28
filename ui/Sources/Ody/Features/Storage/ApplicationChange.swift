import Foundation
import OdyIdentity

package enum ApplicationMutation: Hashable, Sendable, Codable {
    package enum Replaced: Hashable, Sendable {
        case window(WindowID)
        case lastSpace
    }

    case putDirectory([SpaceReference])
    case putWindow(SavedWindow, closedAt: Date?)
    case deleteWindow(WindowID)
    case putLastSpace(SpaceID?)
    case putSessionGeneration(UInt64)

    package var replacedValue: Replaced? {
        switch self {
        case .putWindow(let window, nil): .window(window.id)
        case .putLastSpace: .lastSpace
        case .putWindow, .putDirectory, .deleteWindow, .putSessionGeneration: nil
        }
    }
}

extension ApplicationRecords {
    package func mutations(to after: ApplicationRecords) -> [ApplicationMutation] {
        var mutations: [ApplicationMutation] = []
        if directory != after.directory { mutations.append(.putDirectory(after.directory)) }
        let stored = Self.stored(self)
        let wanted = Self.stored(after)
        for id in wanted.keys.sorted(by: { "\($0)" < "\($1)" }) where stored[id] != wanted[id] {
            guard let entry = wanted[id] else { continue }
            mutations.append(.putWindow(entry.window, closedAt: entry.closedAt))
        }
        for id in stored.keys.sorted(by: { "\($0)" < "\($1)" }) where wanted[id] == nil {
            mutations.append(.deleteWindow(id))
        }
        if lastSpace != after.lastSpace { mutations.append(.putLastSpace(after.lastSpace)) }
        if sessionGeneration != after.sessionGeneration {
            mutations.append(.putSessionGeneration(after.sessionGeneration))
        }
        return mutations
    }

    private struct Stored: Equatable {
        let window: SavedWindow
        let closedAt: Date?
    }

    private static func stored(_ records: ApplicationRecords) -> [WindowID: Stored] {
        var stored = records.windows.mapValues { Stored(window: $0, closedAt: nil) }
        for entry in records.closed { stored[entry.window.id] = Stored(window: entry.window, closedAt: entry.closedAt) }
        return stored
    }
}

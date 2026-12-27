import Foundation
import OdyIdentity

package struct ApplicationRecords: Equatable, Sendable {
    package var directory: [SpaceReference] = []
    package var windows: [WindowID: SavedWindow] = [:]
    package var closed: [ClosedWindow] = []
    package var lastSpace: SpaceID?
    package var sessionGeneration: UInt64 = 0

    package init() {}

    package init(
        directory: [SpaceReference], windows: [SavedWindow], closed: [ClosedWindow], lastSpace: SpaceID?,
        sessionGeneration: UInt64
    ) {
        self.directory = directory
        self.windows = Dictionary(windows.map { ($0.id, $0) }) { first, _ in first }
        self.closed = closed.sorted { $0.closedAt < $1.closedAt }
        self.lastSpace = lastSpace
        self.sessionGeneration = sessionGeneration
    }

    package func closedWindow(_ id: WindowID) -> ClosedWindow? { closed.first { $0.window.id == id } }
}

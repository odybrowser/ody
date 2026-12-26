import Foundation
import ODK
import Observation

@MainActor
@Observable
final class DevToolsState {
    static let shared = DevToolsState()
    static let defaultDimension: CGFloat = 1 / 3

    var sizePreferences: [DevToolsDisplay: CGFloat] = [:]

    func dimension(for side: DevToolsDisplay) -> CGFloat { sizePreferences[side] ?? Self.defaultDimension }
}

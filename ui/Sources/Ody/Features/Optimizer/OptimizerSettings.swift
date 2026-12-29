import Foundation

package struct OptimizerSettings: Equatable, Sendable {
    package static let enabledKey = "optimizerEnabled"
    package static let isEnabledByDefault = true

    package var isEnabled = OptimizerSettings.isEnabledByDefault
    package var interval: TimeInterval = 300
    package var freezeAfter: TimeInterval = 30 * 60
    package var discardAfter: TimeInterval = 4 * 60 * 60
    package var fallbackAfter: TimeInterval = 24 * 60 * 60
    package var retryAfter: TimeInterval = 15 * 60
    package var keptRecent = 10

    package init() {}

    package var longestStep: TimeInterval { 2 * interval }
}

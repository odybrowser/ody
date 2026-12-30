import Foundation

package enum AnalyticsFeature: String, Codable, CaseIterable, Sendable {
    case peek
    case splitView = "split_view"
    case spaces
    case profiles
    case favorites
    case pinnedTabs = "pinned_tabs"
    case folders
    case commandBar = "command_bar"
    case littleOdy = "little_ody"
    case browserImport = "import"
    case adBlocker = "ad_blocker"
    case memorySaver = "memory_saver"
}

package enum EnrollmentKind: String, Sendable { case new, existing, unknown }

package enum SpaceCreationSource: String, Sendable {
    case editor
    case movedItems = "moved_items"
    case folder
}

package enum SpaceCountBucket: String, Sendable {
    case one = "1"
    case two = "2"
    case threeToFive = "3-5"
    case sixOrMore = "6+"

    package init(_ count: Int) {
        switch count {
        case ...1: self = .one
        case 2: self = .two
        case 3...5: self = .threeToFive
        default: self = .sixOrMore
        }
    }
}

package enum AnalyticsFact: Equatable, Sendable {
    case enrolled(EnrollmentKind, previousBuild: String?)
    case updated(previousBuild: String)
    case active(SpaceCountBucket)
    case spaceCreated(SpaceCreationSource)
    case multipleSpacesUsed
    case featureUsed(AnalyticsFeature)

    package var name: String {
        switch self {
        case .enrolled: "installation.enrolled"
        case .updated: "browser.updated"
        case .active: "browser.active"
        case .spaceCreated: "space.created"
        case .multipleSpacesUsed: "space.multiple_used"
        case .featureUsed: "feature.used"
        }
    }

    package var properties: [String: String] {
        switch self {
        case .enrolled(let kind, let previousBuild):
            ["kind": kind.rawValue].merging(previousBuild.map { ["previous_build": $0] } ?? [:]) { first, _ in first }
        case .updated(let previousBuild): ["previous_build": previousBuild]
        case .active(let spaces): ["spaces": spaces.rawValue]
        case .spaceCreated(let source): ["source": source.rawValue]
        case .multipleSpacesUsed: [:]
        case .featureUsed(let feature): ["feature": feature.rawValue]
        }
    }
}

package enum UsageSignal: Equatable, Sendable {
    case activity
    case feature(AnalyticsFeature)
    case spaceCreated(SpaceCreationSource)
}

package enum UsageTrigger: Equatable, Sendable {
    case shows
    case navigates
    case switchesSpace
    case uses(AnalyticsFeature)
}

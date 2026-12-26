#if DEBUG
    import Foundation

    indirect enum RuntimeStep: Decodable {
        case bindWindows
        case openLittle(url: URL?)
        case newTab(window: UUID, url: URL, as: String?)
        case select(window: UUID, tab: UUID)
        case selectSpace(window: UUID, space: UUID)
        case createSpace(window: UUID, name: String, as: String)
        case pin(window: UUID, tab: UUID)
        case favorite(window: UUID, tab: UUID)
        case createProfile(window: UUID, name: String, as: String)
        case setProfile(window: UUID, profile: UUID, spaces: [UUID])
        case deleteProfile(window: UUID, profile: UUID)
        case closeTab(window: UUID, tab: UUID)
        case closeTabs(window: UUID, tabs: [UUID])
        case splitTabs(window: UUID, tabs: [UUID])
        case restoreLastClosed(window: UUID)
        case previewArchived(window: UUID, entry: UUID)
        case navigate(window: UUID, tab: UUID, url: URL)
        case enterAddress(window: UUID, url: URL)
        case goBack(window: UUID, tab: UUID)
        case bindPage(window: UUID, tab: UUID, peek: Bool?, as: String)
        case requestWindowClose(window: UUID)
        case quit
        case scriptQuit(downloads: [Bool]?, failures: [String]?, unlocking: Bool?, holding: Int?)
        case answerDialog(window: UUID, accept: Bool)
        case answerPermission(window: UUID, allow: Bool)
        case engine(name: String, arguments: [String: String]?)
        case lockDirectory(locked: Bool)
        case batch(steps: [RuntimeStep])
        case settle(milliseconds: Int?)
        case wait(milliseconds: Int)
        case runtime(label: String)

        static func handles(_ name: String) -> Bool { CodingKeys(stringValue: name) != nil }
    }
#endif

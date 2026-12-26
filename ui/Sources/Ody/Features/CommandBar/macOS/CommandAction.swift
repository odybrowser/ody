import AppKit
import ODK
import ObjectiveC

struct TypeTravelMenuInfo: Equatable {
    let id: String
    let titleOverride: String?
    let icon: String
    let triggers: [String]
    let bump: Double
    let allowWhenHidden: Bool
}

@MainActor private var typeTravelInfoKey: UInt8 = 0

extension NSMenuItem {
    @MainActor
    var arcTypeTravelInfo: TypeTravelMenuInfo? {
        get { objc_getAssociatedObject(self, &typeTravelInfoKey) as? TypeTravelMenuInfo }
        set { objc_setAssociatedObject(self, &typeTravelInfoKey, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC) }
    }

    @MainActor
    @discardableResult
    func typeTravel(
        _ id: String, icon: String, title: String? = nil, triggers: [String] = [], bump: Double = 0,
        allowWhenHidden: Bool = false
    ) -> NSMenuItem {
        arcTypeTravelInfo = TypeTravelMenuInfo(
            id: id, titleOverride: title, icon: icon, triggers: triggers, bump: bump, allowWhenHidden: allowWhenHidden)
        return self
    }
}

enum SettingsPane: Int, Equatable {
    case general = 0
    case profiles = 1
    case links = 2
    case shortcuts = 3
    case advanced = 4
}

struct CommandAction: Identifiable, Equatable {
    enum Kind: Equatable {
        case menuItem(id: String)
        case openPreferencePane(SettingsPane)
        case openChromiumSettings(ChromiumSettings)
        case openAirTrafficControl
        case focusSpace(UUID)
        case moveToSpace(UUID)
        case browserExtension(String)
        case addExtension
        case manageExtensions
        case renameCurrentTab
        case duplicateCurrentTab
        case resetCurrentTab
        case moveToFavorites
        case removeFromFavorites
        case muteAllTabs
        case unmuteAllTabs
        case convertToHorizontalSplitView
        case convertToVerticalSplitView
        case undoAction
        case redoAction
    }

    struct Capsule: Equatable {
        let title: String
        let icon: String?
    }

    let id: String
    let kind: Kind
    let title: String
    let capsule: Capsule?
    let icon: String
    let extensionIcon: NSImage?
    let bump: Double
    let shortcut: ARCKeyboardShortcut?
    let searchableProperties: [String]
    let tokens: Set<String>

    init(
        id: String, kind: Kind, title: String, capsule: Capsule? = nil, icon: String, extensionIcon: NSImage? = nil,
        triggers: [String] = [], bump: Double = 0, shortcut: ARCKeyboardShortcut? = nil
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.capsule = capsule
        self.icon = icon
        self.extensionIcon = extensionIcon
        self.bump = bump
        self.shortcut = shortcut
        let fullTitle = capsule.map { "\(title) \($0.title)" } ?? title
        var seen: Set<String> = []
        let raw = ([fullTitle] + triggers).map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        let properties = raw.filter { !$0.isEmpty && seen.insert($0).inserted }
        self.searchableProperties = properties
        self.tokens = Set(properties.flatMap { $0.components(separatedBy: " ") }.filter { !$0.isEmpty })
    }

    func matches(lowercaseQuery: String, queryTokens: [String]) -> Bool {
        if !queryTokens.isEmpty, queryTokens.allSatisfy(tokens.contains) { return true }
        return searchableProperties.contains { $0.contains(lowercaseQuery) }
    }

    static func == (lhs: CommandAction, rhs: CommandAction) -> Bool {
        lhs.id == rhs.id && lhs.kind == rhs.kind && lhs.title == rhs.title && lhs.capsule == rhs.capsule
            && lhs.icon == rhs.icon && lhs.shortcut == rhs.shortcut
    }
}

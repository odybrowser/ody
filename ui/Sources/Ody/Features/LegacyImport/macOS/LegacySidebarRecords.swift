import Foundation
import ODK
import OdyApplication
import OdyDomain
import OdyLiveFolders

enum LegacyContainer: Hashable, Codable {
    case standalone(UUID)
    case incognito(UUID)
    case littleBrowser(UUID)
}

enum LegacyWindowContext: Codable {
    case global
    case standalone
    case incognito
}

enum LegacyWindowStyle: Codable {
    case standard(sidebarContext: LegacyWindowContext)
    case little(LegacyLittleState)

    private enum Key: String, CodingKey { case standard, little }
    private enum StandardKey: String, CodingKey { case sidebarContext }

    var sidebarContext: LegacyWindowContext? {
        if case .standard(let context) = self { context } else { nil }
    }

    func container(of windowID: UUID) -> LegacyContainer? {
        switch self {
        case .standard(.global): nil
        case .standard(.standalone): .standalone(windowID)
        case .standard(.incognito): .incognito(windowID)
        case .little: .littleBrowser(windowID)
        }
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: Key.self)
        if values.contains(.little) {
            self = .little(try values.decode(LegacyLittleState.self, forKey: .little))
        } else {
            let standard = try values.nestedContainer(keyedBy: StandardKey.self, forKey: .standard)
            self = .standard(sidebarContext: try standard.decode(LegacyWindowContext.self, forKey: .sidebarContext))
        }
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: Key.self)
        switch self {
        case .standard(let context):
            var standard = values.nestedContainer(keyedBy: StandardKey.self, forKey: .standard)
            try standard.encode(context, forKey: .sidebarContext)
        case .little(let state): try values.encode(state, forKey: .little)
        }
    }
}

struct LegacyProfile: Identifiable, Hashable, Codable {
    let id: UUID
    let favoritesRootID: UUID
    var pendingName: String?

    var dismissedFavoritesHint: Bool?

    private enum CodingKeys: String, CodingKey {
        case id, favoritesRootID, pendingName = "name", dismissedFavoritesHint
    }
}

struct LegacySpace: Identifiable, Hashable, Codable {
    let id: UUID
    var name: String
    var profileID: UUID
    var pinnedRootID: UUID?
    let unpinnedRootID: UUID
    var customInfo: CustomInfo?
    var importedFrom: String?

    struct CustomInfo: Hashable, Codable {
        var windowTheme: WindowTheme?
        var icon: String?
    }

    var theme: WindowTheme { customInfo?.windowTheme ?? .default }
    var icon: String? { customInfo?.icon }

    func rootID(pinned: Bool) -> UUID? { pinned ? pinnedRootID : unpinnedRootID }
}

struct LegacyTab: Identifiable, Hashable {
    enum MuteStatus: String, Codable {
        case mute
        case allowAudio
    }

    let id: UUID
    var title = ""
    var url: URL?
    var viewedAt: Date?
    var openerID: UUID?
    var activeTabBeforeCreationID: UUID?
    var customTitle: String?
    var icon: String?
    var muteStatus: MuteStatus?
    var liveURL: URL?

    var displayTitle: String {
        customTitle ?? url.flatMap { TidyTitleRules.bundled.tidyTitle(title.isEmpty ? nil : title, at: $0) }
            ?? (title.isEmpty ? url?.host() ?? "Untitled" : title)
    }

    func isAt(_ other: URL?) -> Bool {
        guard let url, let other else { return false }
        return normalized(url) == normalized(other)
    }

    private func normalized(_ url: URL) -> String {
        let text = url.absoluteString
        return url.path().count <= 1 && text.hasSuffix("/") ? String(text.dropLast()) : text
    }
}

struct LegacyArchivedTab: Identifiable, Hashable, Codable {
    enum Reason: String, Codable { case manual, auto }

    enum Source: Hashable, Codable { case space(UUID), standaloneSidebar, littleArc }

    let id: UUID
    var title: String
    var url: URL?
    let source: Source?
    let archivedAt: Date
    let reason: Reason

    var spaceID: UUID? { if case .space(let id) = source { id } else { nil } }

    var displayTitle: String { title.isEmpty ? url?.host() ?? "Untitled" : title }

    var address: String {
        guard let url else { return "" }
        var text = url.absoluteString
        if let scheme = url.scheme { text = String(text.dropFirst(scheme.count + 3)) }
        return text.hasSuffix("/") ? String(text.dropLast()) : text
    }
}

extension LegacyArchivedTab {
    private enum EarlierKey: String, CodingKey { case spaceID }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        title = try values.decode(String.self, forKey: .title)
        url = try values.decodeIfPresent(URL.self, forKey: .url)
        let earlier = try decoder.container(keyedBy: EarlierKey.self).decodeIfPresent(UUID.self, forKey: .spaceID)
        source = try values.decodeIfPresent(Source.self, forKey: .source) ?? earlier.map(Source.space)
        archivedAt = try values.decode(Date.self, forKey: .archivedAt)
        reason = try values.decode(Reason.self, forKey: .reason)
    }
}

struct LegacyFolder: Identifiable, Hashable {
    let id: UUID
    var title: String
    var icon: String?

    var gitHub: GitHubLiveFolder?

    var displayTitle: String { title.isEmpty ? "Untitled" : title }
}

struct LegacyItem: Identifiable, Hashable {
    enum Container: String, Codable { case favorites, pinned, unpinned }
    enum Kind: Hashable {
        case container(Container)
        case tab(LegacyTab)
        case folder(LegacyFolder)
        case splitView(LegacySplit)
    }

    let id: UUID
    var parentID: UUID?
    var kind: Kind
    var childIDs: [UUID] = []

    var tab: LegacyTab? {
        if case .tab(let tab) = kind { return tab }
        return nil
    }

    var folder: LegacyFolder? {
        if case .folder(let folder) = kind { return folder }
        return nil
    }

    var container: Container? {
        if case .container(let container) = kind { return container }
        return nil
    }
}

import Foundation
import OdyApplication

enum LegacyFileError: Error {
    case newerVersion(Int)
    case invalid(String)
}

struct LegacyFileVersion: Decodable {
    let version: Int
}

struct LegacySidebarFile: Decodable {
    static let version = 1

    var version = LegacySidebarFile.version
    var profiles: [LegacyProfile]
    var spaces: [LegacySpace]
    var tree: Tree
    var archive: [LegacyArchivedTab]
    var containers: Containers?

    private enum Key: String, CodingKey { case version, profiles, spaces, tree, archive, containers }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: Key.self)
        version = try values.decode(Int.self, forKey: .version)
        profiles = try values.decode([LegacyProfile].self, forKey: .profiles)
        spaces = try values.decode([LegacySpace].self, forKey: .spaces)
        tree = try values.decode(Tree.self, forKey: .tree)
        archive = try values.decodeIfPresent([LegacyArchivedTab].self, forKey: .archive) ?? []
        containers = try values.decodeIfPresent(Containers.self, forKey: .containers)
    }

    struct Containers: Decodable {
        struct Value: Decodable {
            var spaces: [LegacySpace]
            var tree: Tree
        }

        var entries: [(type: LegacyContainer, value: Value)] = []

        init(from decoder: Decoder) throws {
            var values = try decoder.unkeyedContainer()
            while !values.isAtEnd {
                entries.append((try values.decode(LegacyContainer.self), try values.decode(Value.self)))
            }
        }
    }

    struct Tree: Decodable {
        var rootIDs: [UUID]
        var items: [Item]
    }

    struct Item: Codable {
        var id: UUID
        var parentID: UUID?
        var childIDs: [UUID]
        var kind: LegacyItem.Kind

        private enum Key: String, CodingKey {
            case id, parentID, childIDs, type, title, savedTitle, url, viewedAt, openerID, activeTabBeforeCreationID
            case container, splitView, customInfo, savedMuteStatus, liveURL, gitHub
        }

        private struct CustomInfo: Codable { var icon: String? }

        init(_ item: LegacyItem) {
            id = item.id
            parentID = item.parentID
            childIDs = item.childIDs
            kind = item.kind
        }

        var item: LegacyItem { LegacyItem(id: id, parentID: parentID, kind: kind, childIDs: childIDs) }

        init(from decoder: Decoder) throws {
            let values = try decoder.container(keyedBy: Key.self)
            id = try values.decode(UUID.self, forKey: .id)
            parentID = try values.decodeIfPresent(UUID.self, forKey: .parentID)
            childIDs = try values.decodeIfPresent([UUID].self, forKey: .childIDs) ?? []
            let title = try values.decodeIfPresent(String.self, forKey: .title) ?? ""
            switch try values.decode(String.self, forKey: .type) {
            case "container": kind = .container(try values.decode(LegacyItem.Container.self, forKey: .container))
            case "tab":
                let savedTitle = try values.decodeIfPresent(String.self, forKey: .savedTitle)
                kind = .tab(
                    LegacyTab(
                        id: id, title: savedTitle ?? title, url: try values.decodeIfPresent(URL.self, forKey: .url),
                        viewedAt: try values.decodeIfPresent(Date.self, forKey: .viewedAt),
                        openerID: try values.decodeIfPresent(UUID.self, forKey: .openerID),
                        activeTabBeforeCreationID: try values.decodeIfPresent(
                            UUID.self, forKey: .activeTabBeforeCreationID),
                        customTitle: savedTitle == nil || title.isEmpty ? nil : title,
                        icon: try values.decodeIfPresent(CustomInfo.self, forKey: .customInfo)?.icon,
                        muteStatus: try values.decodeIfPresent(LegacyTab.MuteStatus.self, forKey: .savedMuteStatus),
                        liveURL: try values.decodeIfPresent(URL.self, forKey: .liveURL)))
            case "folder":
                kind = .folder(
                    LegacyFolder(
                        id: id, title: title,
                        icon: try values.decodeIfPresent(CustomInfo.self, forKey: .customInfo)?.icon,
                        gitHub: try values.decodeIfPresent(GitHubLiveFolder.self, forKey: .gitHub)))
            case "splitView":
                var data =
                    try values.decodeIfPresent(LegacySplit.self, forKey: .splitView)
                    ?? LegacySplit()
                data.title = title.isEmpty ? nil : title
                kind = .splitView(data)
            case let type:
                throw DecodingError.dataCorruptedError(
                    forKey: .type, in: values, debugDescription: "unknown item type \(type)")
            }
        }

        func encode(to encoder: Encoder) throws {
            var values = encoder.container(keyedBy: Key.self)
            try values.encode(id, forKey: .id)
            try values.encodeIfPresent(parentID, forKey: .parentID)
            if !childIDs.isEmpty { try values.encode(childIDs, forKey: .childIDs) }
            switch kind {
            case .container(let container):
                try values.encode("container", forKey: .type)
                try values.encode(container, forKey: .container)
            case .tab(let tab):
                try values.encode("tab", forKey: .type)
                try values.encodeIfPresent(tab.customTitle, forKey: .title)
                try values.encode(tab.title, forKey: .savedTitle)
                try values.encodeIfPresent(tab.url, forKey: .url)
                try values.encodeIfPresent(tab.viewedAt, forKey: .viewedAt)
                try values.encodeIfPresent(tab.openerID, forKey: .openerID)
                try values.encodeIfPresent(tab.activeTabBeforeCreationID, forKey: .activeTabBeforeCreationID)
                if let icon = tab.icon { try values.encode(CustomInfo(icon: icon), forKey: .customInfo) }
                try values.encodeIfPresent(tab.muteStatus, forKey: .savedMuteStatus)
                try values.encodeIfPresent(tab.liveURL, forKey: .liveURL)
            case .folder(let folder):
                try values.encode("folder", forKey: .type)
                try values.encode(folder.title, forKey: .title)
                try values.encodeIfPresent(folder.gitHub, forKey: .gitHub)
                if let icon = folder.icon { try values.encode(CustomInfo(icon: icon), forKey: .customInfo) }
            case .splitView(let data):
                try values.encode("splitView", forKey: .type)
                try values.encodeIfPresent(data.title, forKey: .title)
                try values.encode(data, forKey: .splitView)
            }
        }
    }

    func state() throws -> LegacySidebar {
        let entries = containers?.entries ?? []
        let trees = [tree] + entries.map(\.value.tree)
        var rootIDs = trees.flatMap(\.rootIDs)
        var items = trees.flatMap(\.items).map(\.item)
        var kept: [LegacyContainer: LegacySpace] = [:]
        for entry in entries {
            guard entry.value.spaces.count == 1, var space = entry.value.spaces.first else {
                throw LegacyFileError.invalid("container \(entry.type) hasn't one space")
            }
            if let pinnedRootID = space.pinnedRootID,
                items.first(where: { $0.id == pinnedRootID })?.childIDs.isEmpty == true
            {
                rootIDs.removeAll { $0 == pinnedRootID }
                items.removeAll { $0.id == pinnedRootID }
                space.pinnedRootID = nil
            }
            kept[entry.type] = space
        }
        var state = LegacySidebar(
            profiles: profiles, spaces: spaces, tree: LegacyTree(rootIDs: rootIDs, items: items), archive: archive)
        state.containers = kept
        try state.validate()
        return state
    }
}

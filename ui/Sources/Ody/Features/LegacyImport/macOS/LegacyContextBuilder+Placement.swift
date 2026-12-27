import Foundation
import OdyDomain
import OdyIdentity
import OdyPersistence

extension LegacyContextBuilder {
    mutating func placeOrdinary(_ item: LegacyItem, in space: LegacySpace) {
        let choice = source.windowChoice(for: item, in: space)
        let id = SpaceID(space.id)
        if choice.isRecoverable, windows.insert(WindowID(choice.primary)).inserted {
            issues.append(.recoverableWindow(space: space.id))
        }
        place(item, in: .container(.ordinary(id, WindowID(choice.primary))), as: "ordinary", window: choice.primary)
        for window in choice.copies {
            issues.append(.ordinaryCopied(item.id, window: window))
            place(item, in: .container(.ordinary(id, WindowID(window))), as: "ordinary", copiedFor: window)
        }
    }

    mutating func place(
        _ item: LegacyItem, in parent: ParentID, as kind: String, window: UUID? = nil,
        copiedFor scope: UUID? = nil, folders allowed: Bool = false, managed: Bool = false
    ) {
        guard let folder = item.folder else {
            placeTab(item, in: parent, as: kind, window: window, copiedFor: scope, managed: managed)
            return
        }
        guard allowed, scope == nil else {
            issues.append(.misplacedFolder(item.id))
            map("folder", item.id, to: "none", item.id, "flattened", scope: scope)
            for child in children(of: item.id) {
                place(child, in: parent, as: kind, window: window, copiedFor: scope)
            }
            return
        }
        let id = FolderID(item.id)
        self.folders.append(
            Folder(
                id: id, title: folder.title, icon: folder.icon,
                management: folder.gitHub == nil ? nil : .gitHubPullRequests,
                choices: folder.gitHub.flatMap { live in
                    let choices = ManagedFolderChoices(
                        hiddenLinks: live.hidden, filters: live.filters.map { Set($0.map(\.rawValue)) },
                        hiddenRepositories: live.hiddenRepositories)
                    return choices.isEmpty ? nil : choices
                }))
        map("folder", item.id, to: "folder", item.id, "retained")
        if let text = folder.gitHub.flatMap(LegacySource.text) {
            attributes.append(LegacyAttribute(source: item.id, name: "gitHub", value: text))
        }
        membership[parent, default: []].append(.folder(id))
        membership[.folder(id)] = []
        for child in children(of: item.id) {
            place(child, in: .folder(id), as: kind, window: window, folders: true, managed: folder.gitHub != nil)
        }
    }

    mutating func placeTab(
        _ item: LegacyItem, in parent: ParentID, as kind: String, window: UUID?, copiedFor scope: UUID?,
        managed: Bool
    ) {
        let panes = item.tab == nil ? children(of: item.id).filter { $0.tab != nil } : []
        guard var tab = source.tabs.tab(item, issues: &issues) else {
            if scope == nil {
                keep(item, as: "split", reason: panes.isEmpty ? "emptySplit" : "oversizedSplit")
                for pane in panes { keep(pane, as: kind, reason: "oversizedSplit") }
            }
            return
        }
        if tab.liveLink != nil, !managed {
            attributes.append(
                LegacyAttribute(source: item.id, name: "liveURL", value: tab.liveLink?.absoluteString ?? ""))
            tab.liveLink = nil
            issues.append(.liveLinkDropped(item.id))
        }
        let disposition = scope == nil ? "retained" : "copied"
        func target(_ id: UUID) -> UUID { scope.map { DerivedIdentifier.make(id, scope: $0) } ?? id }
        let sources = tab.contents.ids.map(\.rawValue)
        if let scope { tab = tab.legacyCopy(for: scope) }
        for id in sources {
            tab.contents[id: ContentID(target(id))]?.session = session(
                of: id, window: scope ?? window, as: target(id))
        }
        if item.tab != nil {
            map(kind, item.id, to: "tab", tab.id.rawValue, disposition, scope: scope)
            map(kind, item.id, to: "content", target(item.id), disposition, scope: scope)
        } else if tab.isSplit {
            map("split", item.id, to: "tab", tab.id.rawValue, disposition, scope: scope)
            for pane in panes {
                map(kind, pane.id, to: "content", target(pane.id), disposition, scope: scope)
                guard scope == nil, let legacy = pane.tab else { continue }
                if let title = legacy.customTitle {
                    attributes.append(LegacyAttribute(source: pane.id, name: "customTitle", value: title))
                }
                if let icon = legacy.icon {
                    attributes.append(LegacyAttribute(source: pane.id, name: "icon", value: icon))
                }
            }
        } else if let pane = panes.first {
            map("split", item.id, to: "tab", tab.id.rawValue, "dissolved", scope: scope)
            map(kind, pane.id, to: "tab", tab.id.rawValue, disposition, scope: scope)
            map(kind, pane.id, to: "content", target(pane.id), disposition, scope: scope)
        }
        tabs.append(tab)
        membership[parent, default: []].append(.tab(tab.id))
    }

    mutating func session(of content: UUID, window: UUID?, as target: UUID) -> SessionLink? {
        let held = source.sessions.filter { $0.key.itemId == content && $0.key.browser.contextID == profile }
        let match =
            if let window {
                held.first { $0.key.browser.windowID == window }
            } else {
                held.min { $0.key.browser.windowID.uuidString < $1.key.browser.windowID.uuidString }
            }
        guard let match else { return nil }
        carriedSessions[match.key] = target
        return SessionLink(
            session: TabSessionID(rawValue: match.value), window: WindowID(match.key.browser.windowID), generation: 0)
    }
}

extension Tab {
    func legacyCopy(for scope: UUID) -> Tab {
        func derived(_ id: ContentID) -> ContentID { ContentID(DerivedIdentifier.make(id.rawValue, scope: scope)) }
        var copy = Tab(
            id: TabID(DerivedIdentifier.make(id.rawValue, scope: scope)), contents: [], layout: layout,
            customTitle: customTitle, icon: icon, createdAt: createdAt, viewedAt: viewedAt, liveLink: liveLink)
        for content in contents {
            copy.contents.append(
                Content(
                    id: derived(content.id), address: content.address, title: content.title, mute: content.mute,
                    opener: content.opener, shownBeforeCreation: content.shownBeforeCreation))
        }
        copy.layout?.proportions = Dictionary(
            uniqueKeysWithValues: (layout?.proportions ?? [:]).map { (derived($0.key), $0.value) })
        return copy
    }
}

import Foundation
import OdyApplication
import OdyDomain

@MainActor
struct LegacyDrop {
    let model: WindowModel
    let payload: DropPayload
    let placement: DropPlacement

    private var state: SidebarState { model.state }

    private var grab: SidebarGrab? {
        if case .items(let grab) = payload { grab } else { nil }
    }

    private var lead: UUID? { grab.map { LegacySidebarCommands.id(of: $0.lead) } }

    private var members: [UUID] { grab?.members.map(LegacySidebarCommands.id) ?? [] }

    private var moved: [UUID] {
        if !members.isEmpty { return state.topLevelItemIDs(in: members) }
        return lead.map { [$0] } ?? []
    }

    private var movesFolder: Bool { moved.contains { state.tree.folder($0) != nil } }

    private var leadTab: UUID? {
        guard let lead else { return nil }
        return state.splitView(lead) == nil ? lead : state.tree.tabs(under: lead).first?.id
    }

    private var plainLead: UUID? { lead.flatMap { state.tree.tab($0) == nil ? nil : $0 } }

    var isAccepted: Bool {
        switch placement {
        case .favorites(let space, _):
            grab != nil && !movesFolder && model.sidebarContext == .global && state.space(space.rawValue) != nil
        case .list(let list, _):
            parent(of: list).map { parent in
                if case .ordinary = list, movesFolder { return false }
                return canMove(into: parent)
            } ?? false
        case .into(let folder): canMove(into: folder.rawValue)
        case .join(let row, _): canJoin(LegacySidebarCommands.id(of: row))
        case .panes: canSplit
        }
    }

    func joinCount(onto row: UUID) -> Int { model.combinedTabIDs(members, onto: row).count }

    func commit() -> Bool {
        guard let lead, isAccepted else { return false }
        switch placement {
        case .join(let row, let last):
            let target = LegacySidebarCommands.id(of: row)
            if !members.isEmpty {
                model.combineIntoSplitView(members, onto: target, last: last)
            } else if let leadTab {
                model.combineIntoSplitView(leadTab, onto: target, last: last)
            }
        case .panes(let proposal):
            guard let leadTab else { return false }
            model.presentation.proposal = proposal
            model.acceptSplitViewDrop(of: leadTab)
        case .into(let folder):
            if members.isEmpty {
                model.moveItem(lead, into: folder.rawValue, at: nil)
            } else {
                let moving = Set(members)
                let anchor = state.tree[folder.rawValue]?.childIDs.last { !moving.contains($0) }
                model.moveItems(members, into: folder.rawValue, after: anchor)
            }
        case .favorites(let space, let index):
            if !members.isEmpty { return commit { model.favorite(members, at: index) } }
            guard let leadTab else { return false }
            let favorites = state.favoriteEntries(for: space.rawValue)
            let from = grab?.origin == .favorites ? favorites.firstIndex { $0.id == lead } : nil
            model.favorite([leadTab], at: from.map { $0 < index ? index + 1 : index } ?? index)
        case .list(let list, let index):
            guard let parent = parent(of: list) else { return false }
            if members.isEmpty {
                model.moveItem(lead, into: parent, at: index)
            } else {
                let top = state.topLevelItemIDs(in: members)
                let siblings = state.tree[parent]?.childIDs ?? []
                model.moveItems(top, into: parent, after: siblings.prefix(index).last { !top.contains($0) })
            }
        }
        return true
    }

    func open(_ link: URL) -> Bool {
        guard isAccepted else { return false }
        switch placement {
        case .join(let row, let last):
            model.openDroppedLink(link, inSplitView: LegacySidebarCommands.id(of: row), last: last)
        case .into(let folder): model.openDroppedLink(link, into: folder.rawValue, at: nil)
        case .list(let list, let index):
            guard let parent = parent(of: list) else { return false }
            model.openDroppedLink(link, into: parent, at: index)
        case .favorites, .panes: return false
        }
        return true
    }

    private func commit(_ change: () -> Void) -> Bool {
        change()
        return true
    }

    private func parent(of list: DropPlacement.List) -> UUID? {
        switch list {
        case .pinned(let space): state.space(space.rawValue)?.pinnedRootID
        case .ordinary(let space): state.space(space.rawValue)?.unpinnedRootID
        case .folder(let folder): state.tree.folder(folder.rawValue)?.id
        }
    }

    private func canMove(into parent: UUID) -> Bool {
        guard grab != nil else {
            return state.tree.folder(parent)?.gitHub == nil
                && (state.tree[parent]?.container != nil || state.containerDepth(of: parent) != nil)
        }
        return !moved.isEmpty && moved.allSatisfy { state.canMoveItem($0, into: parent) }
    }

    private func canJoin(_ row: UUID) -> Bool {
        guard state.tree[row] != nil else { return false }
        guard grab != nil else { return model.canDropLink(inSplitView: row) }
        if !members.isEmpty { return !model.combinedTabIDs(members, onto: row).isEmpty }
        return plainLead.map { model.canCombineIntoSplitView($0, onto: row) } ?? false
    }

    private var canSplit: Bool {
        guard members.isEmpty, let tab = plainLead, model.library == nil, !model.coversWindow else { return false }
        guard let anchor = model.selectedTabID else { return true }
        let presented = model.presentedTabIDs
        if presented == [tab] { return model.canAddSplitViewPane }
        return !presented.contains(tab) && state.canMoveIntoSplitView(tab, of: anchor, in: model.selectedSpaceID)
    }
}

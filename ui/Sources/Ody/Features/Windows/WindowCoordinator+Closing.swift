import Foundation
import OdyIdentity

extension WindowCoordinator {
    package func settlesClose(of page: PageID) -> Bool {
        closingPages[page].flatMap { closingGroups[$0]?.finish } != nil
    }

    package func gather(
        _ group: UUID, finish: (@MainActor (ClosingResult) -> Void)? = nil, _ requests: () -> Void
    ) {
        var gathered = closingGroups[group] ?? ClosingGroup(id: group)
        gathered.isSealed = false
        if let finish { gathered.finish = finish }
        closingGroups[group] = gathered
        requests()
        closingGroups[group]?.isSealed = true
        settle(group)
    }

    @discardableResult
    package func requestClose(_ page: PageID, in group: UUID? = nil) -> Bool {
        guard closingPages[page] == nil, let binding = index.pages[page], let held = self.page(page) else {
            return false
        }
        if let key = index.key(of: page) {
            guard index.contents[key]?.phase == .live else { return false }
            index.setPhase(.closing, of: key)
        }
        let id = group ?? UUID()
        var joined = closingGroups[id] ?? ClosingGroup(id: id, isSealed: true)
        joined.members.append(ClosingGroup.Member(role: binding.role, page: page))
        closingGroups[id] = joined
        closingPages[page] = id
        held.releaseFreezeVote()
        held.requestClose()
        return true
    }

    package func close(
        _ contents: [ContentID], in context: ContextID, finish: @escaping @MainActor (ClosingResult) -> Void
    ) {
        let group = UUID()
        gather(group, finish: finish) {
            for content in contents {
                let key = ContentKey(context: context, content: content)
                cancelCreation(key)
                guard let page = index.contents[key]?.page else {
                    note(.closed(reopenHandles.removeValue(forKey: key)), of: content, in: group)
                    continue
                }
                if !requestClose(page, in: group) { note(.busy, of: content, in: group) }
            }
        }
    }

    private func note(_ outcome: CloseOutcome, of content: ContentID, in group: UUID) {
        closingGroups[group]?.members.append(
            ClosingGroup.Member(role: .content(content), page: nil, outcome: outcome))
    }

    func noteOutcome(_ outcome: CloseOutcome, of page: PageID) {
        guard let group = closingPages[page],
            let member = closingGroups[group]?.members.firstIndex(where: { $0.page == page }),
            closingGroups[group]?.members[member].outcome == nil
        else { return }
        closingGroups[group]?.members[member].outcome = outcome
    }

    func resolveClose(of page: PageID, as outcome: CloseOutcome) {
        guard delivering != page, let group = closingPages[page] else { return }
        noteOutcome(outcome, of: page)
        closingPages[page] = nil
        settle(group)
    }

    private func settle(_ group: UUID) {
        guard let result = closingGroups[group]?.result, let ended = closingGroups.removeValue(forKey: group) else {
            return
        }
        ended.finish?(result)
    }
}

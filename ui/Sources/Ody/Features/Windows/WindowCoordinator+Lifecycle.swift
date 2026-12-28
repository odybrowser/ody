import Foundation
import OdyIdentity

extension WindowCoordinator {
    package var liveContents: [ContentKey] {
        index.contents.compactMap { $0.value.page == nil ? nil : $0.key }
    }

    package func lifecycle(of key: ContentKey) -> LiveLifecycle? { page(of: key)?.lifecycle }

    package func holdsFreezeVote(_ key: ContentKey) -> Bool { page(of: key)?.holdsFreezeVote ?? false }

    package func isPresented(_ key: ContentKey) -> Bool {
        let anchor = PeekAnchor(key.content.rawValue)
        return runtimes.values.contains {
            $0.host?.presents(key.content) == true || $0.owners[key.context]?.peeks[anchor] != nil
        }
    }

    package func isKeptActive(_ key: ContentKey) -> Bool {
        page(of: key)?.addresses.contains { keepsActive($0, key.context) } ?? false
    }

    package func discard(_ key: ContentKey) async -> LifecycleAnswer {
        guard let page = page(of: key) else { return .unknown }
        if let refusal = refusal(of: key) { return refusal }
        guard page.lifecycle != .discarded else { return request(key) { $0.discard() } }
        let voted = page.holdsFreezeVote
        let stamp = wantedAt[key]
        let thawed = await thaws(page)
        guard thawed, self.page(of: key) === page, wantedAt[key] == stamp else { return .unknown }
        if let busy = await busy(key) { return busy }
        let answer = request(key) { $0.discard() }
        if voted, answer != .done { _ = request(key) { $0.voteToFreeze() } }
        return answer
    }

    package func freeze(_ key: ContentKey) async -> LifecycleAnswer {
        guard let page = page(of: key) else { return .unknown }
        if let refusal = refusal(of: key) { return refusal }
        guard page.lifecycle != .discarded else { return request(key) { $0.voteToFreeze() } }
        return await busy(key) ?? request(key) { $0.voteToFreeze() }
    }

    private func thaws(_ page: Engine.Page) async -> Bool {
        page.releaseFreezeVote()
        var waits = 0
        while page.lifecycle == .frozen, waits < 20 {
            try? await Task.sleep(for: .milliseconds(100))
            waits += 1
        }
        return page.lifecycle != .frozen
    }

    private func busy(_ key: ContentKey) async -> LifecycleAnswer? {
        guard let asked = index.contents[key]?.page, let page = page(of: key) else { return .unknown }
        let stamp = wantedAt[key]
        let requests = await page.requestsInFlight()
        guard !Task.isCancelled, index.contents[key]?.page == asked, self.page(of: key) === page,
            wantedAt[key] == stamp, let requests
        else { return .unknown }
        return requests == 0 ? nil : .refused([.pendingWork])
    }

    package func releaseFreeze(of key: ContentKey) {
        page(of: key)?.releaseFreezeVote()
    }

    func wanted(_ key: ContentKey) {
        wantedAt[key] = .now
        releaseFreeze(of: key)
    }

    func forgetEndedWants() {
        guard wantedAt.keys.contains(where: { index.contents[$0] == nil }) else { return }
        wantedAt = wantedAt.filter { index.contents[$0.key] != nil }
    }

    private func request(_ key: ContentKey, _ ask: (Engine.Page) -> LifecycleAnswer) -> LifecycleAnswer {
        guard let page = page(of: key) else { return .unknown }
        return refusal(of: key) ?? ask(page)
    }

    private func refusal(of key: ContentKey) -> LifecycleAnswer? {
        guard let entry = index.contents[key], let id = entry.page, let page = page(of: key) else { return .unknown }
        let holds = holds(on: key, entry: entry, page: id)
        guard !holds.isEmpty else { return nil }
        page.releaseFreezeVote()
        return .refused(holds)
    }

    private func holds(on key: ContentKey, entry: ContentIndex.Entry, page: PageID) -> Set<LifecycleHold> {
        var holds: Set<LifecycleHold> = []
        let runtime = runtimes[entry.holder]
        if entry.phase == .creating || entry.phase == .transferring || deferredHandoffs[key] != nil {
            holds.insert(.moving)
        }
        if entry.phase == .closing || closingPages[page] != nil || runtime?.isClosing != false {
            holds.insert(.closing)
        }
        if isShuttingDown || isLeavingForQuit || runtime?.isAskingToLeave != false { holds.insert(.leaving) }
        if isPresented(key) { holds.insert(.presented) }
        if isKeptActive(key) { holds.insert(.keptActive) }
        return holds
    }
}

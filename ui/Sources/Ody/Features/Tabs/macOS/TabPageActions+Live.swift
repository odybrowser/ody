import Foundation
import ODK
import OdyApplication
import OdyDomain

extension TabPageActions {
    func audio(of content: ContentID) -> (isAudible: Bool, isMuted: Bool)? {
        pages.live(content).map { ($0.isAudible, $0.isMuted) }
    }

    func toggleMuted(_ content: ContentID) {
        guard let page = pages.live(content) else { return }
        page.isMuted.toggle()
        _ = try? records.store(holding: content)?.commit(.setMute(content, page.isMuted ? .muted : .audible))
    }

    func toggleMuted(page: UUID) {
        if let content = pages.content(showing: page) { toggleMuted(content) }
    }

    func toggleMuted(_ contents: [ContentID]) {
        let live = contents.compactMap(pages.live)
        let muted = live.isEmpty || live.contains { !$0.isMuted }
        for page in live { page.isMuted = muted }
        for (store, contents) in grouped(contents) {
            _ = try? store.commit(contents.map { .setMute($0, muted ? .muted : .audible) })
        }
    }

    func setAllMuted(_ muted: Bool) {
        var changed: [ContentID] = []
        for peer in pages.peers() {
            for (content, page) in peer.contents where muted ? (page.isAudible && !page.isMuted) : page.isMuted {
                page.isMuted = muted
                changed.append(content)
            }
        }
        for (store, contents) in grouped(changed) {
            _ = try? store.commit(contents.map { .setMute($0, muted ? .muted : .audible) })
        }
    }

    var canResetSelected: Bool { selection.current.map(hasLeft) ?? false }

    func resetSelected() {
        guard let content = selection.current, let url = records.content(content)?.address else { return }
        pages.live(content)?.load(url)
    }

    var canResetPinned: Bool { !movedPinned.isEmpty }

    func resetPinned() {
        for content in movedPinned {
            if let url = records.content(content)?.address { pages.live(content)?.load(url) }
        }
    }

    func share(_ content: ContentID) {
        switching.select(content)
        pages.live(content)?.shareThisTab()
    }

    private var movedPinned: [ContentID] {
        let space = selection.shownSpace
        guard let store = records.store(owning: space) else { return [] }
        return store.records.tabs(under: .container(.pinned(space)))
            .flatMap { store.tab($0)?.contents.ids.elements ?? [] }.filter(hasLeft)
    }

    private func hasLeft(_ content: ContentID) -> Bool {
        guard records.keepsAddress(content), let url = pages.live(content)?.url else { return false }
        return records.content(content)?.isAt(url) == false
    }

    private func grouped(_ contents: [ContentID]) -> [(TabStore, [ContentID])] {
        var groups: [ContextID: (TabStore, [ContentID])] = [:]
        for content in contents {
            guard let store = records.stores.stores.values.first(where: { $0.records.content(content) != nil }) else {
                continue
            }
            groups[store.context, default: (store, [])].1.append(content)
        }
        return Array(groups.values)
    }
}

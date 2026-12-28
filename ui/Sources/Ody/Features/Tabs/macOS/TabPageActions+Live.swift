import Foundation
import ODK
import OdyApplication
import OdyDomain
import OdyIdentity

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

    func share(_ content: ContentID) {
        switching.select(content)
        pages.live(content)?.shareThisTab()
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

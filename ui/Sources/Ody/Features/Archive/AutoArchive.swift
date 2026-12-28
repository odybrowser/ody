import Foundation
import OdyDomain
import OdyIdentity

@MainActor
package final class AutoArchive {
    private let stores: ContextStores
    private let storage: StorageCoordinator
    private let host: any AutoArchiveHost
    private var sweep: Task<Void, Never>?
    private var littleSweep: Task<Void, Never>?

    package init(stores: ContextStores, storage: StorageCoordinator, host: any AutoArchiveHost) {
        self.stores = stores
        self.storage = storage
        self.host = host
    }

    package func start() {
        sweep = Task { [weak self] in
            while let self, !Task.isCancelled {
                archiveDue()
                try? await Task.sleep(for: .seconds(15 * 60))
            }
        }
        littleSweep = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            while let self, !Task.isCancelled {
                archiveIdleLittle()
                try? await Task.sleep(for: .seconds(300))
            }
        }
    }

    package func stop() {
        sweep?.cancel()
        littleSweep?.cancel()
    }

    package func archiveDue(at now: Date = .now) {
        guard !storage.isFrozen else { return }
        let shown = host.presented
        for store in stores.regularStores {
            let age = AutoArchiveThresholds.threshold(for: store.context.profile.rawValue).seconds
            var due: [Tab] = []
            var viewed: [TabEdit] = []
            for list in store.records.membership.keys {
                guard case .ordinary(let space, _) = list.container, store.space(space)?.isShared == true else {
                    continue
                }
                for tab in store.records.tabs(under: list).compactMap(store.tab) {
                    let isShown = tab.contents.ids.contains(where: shown.contains)
                    if let viewedAt = tab.viewedAt, !isShown, now.timeIntervalSince(viewedAt) > age {
                        due.append(tab)
                    } else if tab.viewedAt == nil || isShown {
                        viewed.append(.markViewed(tab.id, at: now))
                    }
                }
            }
            if !viewed.isEmpty { _ = try? store.commit(viewed) }
            archive(due, in: store, at: now)
        }
    }

    private func archive(_ tabs: [Tab], in store: TabStore, at now: Date) {
        let context = store.context
        let live = tabs.filter { tab in tab.contents.ids.contains { host.isLive($0, in: context) } }
        let resting = tabs.filter { tab in !live.contains { $0.id == tab.id } }
        if !resting.isEmpty { _ = try? store.commit(.archive(resting.map(\.id), .auto, at: now)) }
        for tab in live {
            host.close(tab.contents.ids.elements, in: context) { [weak store] result in
                if !result.kept.isEmpty {
                    _ = try? store?.commit(.markViewed(tab.id, at: .now))
                } else if result.busy.isEmpty {
                    _ = try? store?.commit(.archive([tab.id], .auto, at: .now))
                }
            }
        }
    }

    private func archiveIdleLittle() {
        guard !storage.isFrozen else { return }
        let before = Date.now.addingTimeInterval(-LittleBrowserPreferences.autoArchiveThreshold.seconds)
        host.archiveLittleWindows { LittleIdle.isIdle($0, since: before) }
    }
}

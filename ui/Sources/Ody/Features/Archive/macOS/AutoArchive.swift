import Foundation
import ODK
import OdyApplication
import OdyDomain

@MainActor
final class AutoArchive {
    private unowned let app: ApplicationScope
    private var sweep: Task<Void, Never>?
    private var littleSweep: Task<Void, Never>?

    init(app: ApplicationScope) {
        self.app = app
    }

    func start() {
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

    func stop() {
        sweep?.cancel()
        littleSweep?.cancel()
    }

    func archiveDue(at now: Date = .now) {
        guard !app.storage.coordinator.isFrozen else { return }
        let shown = Set(app.windows.all.flatMap(\.selection.presented))
        for store in app.stores.regularStores {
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
        let runtime = app.runtime
        let context = store.context
        let live = tabs.filter { tab in
            tab.contents.ids.contains { runtime.page(of: ContentKey(context: context, content: $0)) != nil }
        }
        let resting = tabs.filter { tab in !live.contains { $0.id == tab.id } }
        if !resting.isEmpty { _ = try? store.commit(.archive(resting.map(\.id), .auto, at: now)) }
        for tab in live {
            runtime.close(tab.contents.ids.elements, in: context) { [weak store] result in
                guard result.kept.isEmpty, result.busy.isEmpty else { return }
                _ = try? store?.commit(.archive([tab.id], .auto, at: .now))
            }
        }
    }

    private func archiveIdleLittle() {
        guard !app.storage.coordinator.isFrozen else { return }
        let before = Date.now.addingTimeInterval(-LittleBrowserPreferences.autoArchiveThreshold.seconds)
        for window in app.windows.all where window.kind == .little {
            guard let space = window.records.ownSpace else { continue }
            let tabs = window.records.contents(in: space).map { content in
                let page = window.pages.contents[content]
                return LittleIdleTab(
                    lastActive: window.state.activeAt(content), isLive: page != nil,
                    isInUse: page.map { $0.isAudible || $0.isCameraOn || $0.isMicrophoneOn } ?? false)
            }
            if LittleIdle.isIdle(tabs, since: before) { window.archiveLittlePages() }
        }
    }
}

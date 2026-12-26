import Foundation
import OdyApplication

@MainActor
final class LegacyLiveFolderHost: LiveFolderHost {
    private weak var store: SidebarStore?

    init(store: SidebarStore) { self.store = store }

    var isQuitting: Bool { store?.quitting ?? true }

    func liveFolder(_ id: UUID) -> GitHubLiveFolder? { store?.state.tree.folder(id)?.gitHub }

    func hasRows(_ id: UUID) -> Bool { store?.state.tree.tabs(under: id).contains { $0.liveURL != nil } ?? false }

    func apply(_ result: Result<[GitHubPullRequest], GitHubFolderError>, to id: UUID, at now: Date) {
        guard let store else { return }
        store.edit { state in
            if case .success(let requests) = result {
                state.applyPullRequests(requests, to: id, keeping: Set(store.windows.compactMap(\.selectedTabID)))
            }
            state.updateLiveFolder(id) { data in
                data.lastFetch = now
                switch result {
                case .success:
                    data.error = nil
                    data.failedSince = nil
                case .failure(let error):
                    data.error = error
                    data.failedSince = data.failedSince ?? now
                }
            }
        }
    }
}

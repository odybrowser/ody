#if DEBUG
    import Foundation
    import OdyApplication
    import OdyDomain

    @MainActor
    final class RehearsalObserver {
        private let lifetime = ControllerLifetime()
        private var followed: Set<ObjectIdentifier> = []
        private var observed: [RehearsalReport.Observed] = []
        private var reopened: [Reopened] = []

        func follow(_ model: CandidateModel) {
            for store in model.stores.stores.values where followed.insert(ObjectIdentifier(store)).inserted {
                let changes = store.changes()
                lifetime.run(ObjectIdentifier(store)) { [weak self] in
                    for await change in changes {
                        self?.observed.append(
                            RehearsalReport.Observed(
                                context: change.context, revision: change.revision,
                                mutations: change.changes.mutations.count, structural: change.changes.isStructural))
                    }
                }
            }
            for attached in model.windows.values {
                attached.closed.onReopen = { [weak self] in self?.reopened.append($0) }
            }
        }

        func drain(into entry: inout RehearsalReport.Entry) {
            entry.observed = observed
            entry.reopened = reopened.filter { !$0.context.isPrivate }
            entry.privateReopened = reopened.filter(\.context.isPrivate).map {
                RehearsalReport.PrivateReopened(
                    restored: $0.restored.count, contents: $0.contents.count, alreadyOpen: $0.alreadyOpen.count,
                    kept: $0.kept.count, handles: $0.handles.count, focused: $0.focused != nil, revision: $0.revision)
            }
            observed = []
            reopened = []
        }

        func end() {
            lifetime.end()
        }
    }
#endif

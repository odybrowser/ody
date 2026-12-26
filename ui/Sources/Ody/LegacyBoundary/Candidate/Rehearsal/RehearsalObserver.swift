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
        private var directoryChanges = 0
        private var closings: [RehearsalReport.Closing] = []

        func note(_ result: ClosingResult, in context: ContextID, rejection: EditRejection?) {
            let isPrivate = context.isPrivate
            closings.append(
                RehearsalReport.Closing(
                    closed: result.closed.count, kept: result.kept.count, released: result.released.count,
                    busy: result.busy.count, handleCount: result.handles.count,
                    handles: isPrivate ? nil : result.handles.values.map(\.rawValue).sorted(),
                    failure: rejection.map { isPrivate ? $0.reason.rawValue : "\($0)" }))
        }

        func follow(_ model: CandidateModel) {
            if followed.insert(ObjectIdentifier(model.stores)).inserted {
                let directory = model.stores.directoryChanges()
                lifetime.run(ObjectIdentifier(model.stores)) { [weak self] in
                    for await _ in directory { self?.directoryChanges += 1 }
                }
            }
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
            entry.directoryChanges = directoryChanges
            entry.closings = closings
            closings = []
            observed = []
            reopened = []
            directoryChanges = 0
        }

        func end() {
            lifetime.end()
        }
    }
#endif

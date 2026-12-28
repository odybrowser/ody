import Foundation
import OdyDomain
import OdyIdentity

@MainActor
package final class SessionReconciler: RestoreMatching {
    package struct Expected: Hashable, Sendable, Codable {
        package let window: WindowID
        package let context: ContextID
    }

    package let generation: UInt64
    package private(set) var claims: SessionClaims
    package private(set) var awaiting: Set<Expected> = []
    package private(set) var resolved: Set<Expected> = []
    package private(set) var outcomes: [RestoreOutcome] = []
    package private(set) var isRegistrationFinished = false
    package private(set) var obsoleteAtStart = 0
    package private(set) var fallbacks = 0
    private let stores: ContextStores

    package init(stores: ContextStores, application: ApplicationStore) {
        self.stores = stores
        generation = application.records.sessionGeneration + 1
        application.commit(.setSessionGeneration(generation))
        claims = SessionClaims(stores.regularStores.map(\.records), current: generation)
        obsoleteAtStart = claims.obsolete.count
        unlink(claims.obsolete)
        claims.dismissObsolete()
    }

    package func register(_ window: WindowID, in context: ContextID) {
        let expected = Expected(window: window, context: context)
        guard !context.isPrivate, !resolved.contains(expected) else { return }
        awaiting.insert(expected)
    }

    package func finishRegistration() {
        isRegistrationFinished = true
    }

    package func resolve(_ batch: RestoreBatch, accepts: (ContentID) -> Bool) -> [ContentID?] {
        guard !batch.context.isPrivate else { return batch.sessions.map { _ in nil } }
        let expected = Expected(window: batch.window, context: batch.context)
        var verdicts: [RestoreVerdict] = []
        var bound: [ContentID?] = []
        var refused: [ContentKey] = []
        var seen: Set<TabSessionID> = []
        for session in batch.sessions {
            guard seen.insert(session).inserted else {
                verdicts.append(.duplicatePage)
                bound.append(nil)
                continue
            }
            guard let key = claims.match(session, in: batch.context, for: batch.window) else {
                verdicts.append(verdict(ofUnclaimed: session, in: batch.context))
                bound.append(nil)
                continue
            }
            let exists = stores.store(key.context)?.records.content(key.content) != nil
            guard exists, accepts(key.content) else {
                claims.resolve(key, as: .retired)
                refused.append(key)
                verdicts.append(.refused)
                bound.append(nil)
                continue
            }
            claims.resolve(key, as: .bound)
            verdicts.append(.bound)
            bound.append(key.content)
        }
        let unmatched = claims.captured(for: batch.window, in: batch.context)
        for key in unmatched { claims.resolve(key, as: .retired) }
        unlink(refused + unmatched)
        outcomes.append(
            RestoreOutcome(
                window: batch.window, context: batch.context, isRepeat: resolved.contains(expected),
                verdicts: verdicts, bound: bound.compactMap { $0 }, retiredAfter: unmatched.count))
        awaiting.remove(expected)
        resolved.insert(expected)
        return bound
    }

    package func fallback(_ content: ContentID, in context: ContextID) {
        let key = ContentKey(context: context, content: content)
        guard claims.isPending(key) else { return }
        claims.resolve(key, as: .retired)
        fallbacks += 1
        unlink([key])
    }

    @discardableResult
    package func capture(_ live: [ContentKey: LiveSession]) -> Bool {
        var captured = true
        for store in stores.regularStores {
            var edits: [TabEdit] = []
            for tab in store.records.tabs.values.sorted(by: { "\($0.id)" < "\($1.id)" }) {
                for content in tab.contents {
                    let key = ContentKey(context: store.context, content: content.id)
                    let wanted: SessionLink?
                    if let session = live[key] {
                        wanted = SessionLink(session: session.session, window: session.window, generation: generation)
                    } else if content.session?.generation == generation {
                        wanted = nil
                    } else {
                        wanted = content.session
                    }
                    if wanted != content.session { edits.append(.linkSession(content.id, wanted)) }
                }
            }
            if !edits.isEmpty, (try? store.commit(edits)) == nil { captured = false }
        }
        return captured
    }

    private func verdict(ofUnclaimed session: TabSessionID, in context: ContextID) -> RestoreVerdict {
        switch claims.resolution(of: session, in: context) {
        case .bound: .duplicateContent
        case .retired: .retired
        case nil: claims.isHeld(session, outside: context) ? .wrongContext : .unmatched
        }
    }

    private func unlink(_ keys: [ContentKey]) {
        for (context, keys) in Dictionary(grouping: keys, by: \.context) {
            guard let store = stores.store(context) else { continue }
            let edits = keys.filter { store.records.content($0.content) != nil }.map {
                TabEdit.linkSession($0.content, nil)
            }
            if !edits.isEmpty { _ = try? store.commit(edits) }
        }
    }
}

package struct LiveSession: Hashable, Sendable {
    package let session: TabSessionID
    package let window: WindowID

    package init(session: TabSessionID, window: WindowID) {
        self.session = session
        self.window = window
    }
}

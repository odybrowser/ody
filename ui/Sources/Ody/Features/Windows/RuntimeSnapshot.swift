import Foundation
import OdyDomain

package struct RuntimeSnapshot: Encodable, Sendable {
    package struct Context: Encodable, Sendable {
        package let context: ContextID
        package let hasBrowser: Bool
        package let contents: [ContentID: PageID]
        package let peeks: [UUID: PageID]
    }

    package struct Window: Encodable, Sendable {
        package let window: WindowID
        package let kind: WindowKind
        package let isClosing: Bool
        package let contexts: [Context]
    }

    package struct Entry: Encodable, Sendable {
        package let context: ContextID
        package let content: ContentID
        package let holder: WindowID
        package let generation: UInt64
        package let phase: ContentPhase
        package let page: PageID?
    }

    package let windows: [Window]
    package let entries: [Entry]
    package let pages: Int
    package let consumers: Int
    package let detachedConsumers: Int
    package let pendingCreations: Int
    package let failedCreations: Int
    package let closingPages: Int
    package let closingGroups: Int
    package let deferredHandoffs: Int
    package let leaveChecksQueued: Int
    package let isShuttingDown: Bool
    package let closedWindows: [ClosedWindowRecord]
    package let violations: [String]
}

extension WindowCoordinator {
    package var snapshot: RuntimeSnapshot {
        let shown = windows.compactMap { runtimes[$0] }.map { runtime in
            RuntimeSnapshot.Window(
                window: runtime.id, kind: runtime.kind, isClosing: runtime.isClosing,
                contexts: runtime.owners.values.sorted { "\($0.context)" < "\($1.context)" }.map { owner in
                    RuntimeSnapshot.Context(
                        context: owner.context, hasBrowser: owner.browser != nil,
                        contents: owner.contents.mapValues(\.id),
                        peeks: Dictionary(uniqueKeysWithValues: owner.peeks.map { ($0.key.rawValue, $0.value.id) }))
                })
        }
        let entries = index.contents.sorted { "\($0.key.content)" < "\($1.key.content)" }.map {
            RuntimeSnapshot.Entry(
                context: $0.key.context, content: $0.key.content, holder: $0.value.holder,
                generation: $0.value.generation, phase: $0.value.phase, page: $0.value.page)
        }
        return RuntimeSnapshot(
            windows: shown, entries: entries, pages: index.pages.count, consumers: subscriptions.count,
            detachedConsumers: subscriptions.keys.count { index.pages[$0] == nil },
            pendingCreations: creations.count, failedCreations: failures.count, closingPages: closingPages.count,
            closingGroups: closingGroups.count, deferredHandoffs: deferredHandoffs.count,
            leaveChecksQueued: leaveChecks.queued, isShuttingDown: isShuttingDown, closedWindows: closedWindows,
            violations: violations)
    }

    package var violations: [String] {
        var found: [String] = []
        var held: Set<PageID> = []
        for runtime in runtimes.values {
            for owner in runtime.owners.values {
                for (role, page) in owner.held {
                    if !held.insert(page.id).inserted { found.append("page \(page.id) is held twice") }
                    let binding = index.pages[page.id]
                    if binding?.window != runtime.id || binding?.context != owner.context || binding?.role != role {
                        found.append("page \(page.id) is held outside its index entry")
                    }
                    if subscriptions[page.id] == nil { found.append("page \(page.id) has no consumer") }
                }
            }
        }
        for page in index.pages.keys where !held.contains(page) { found.append("page \(page) has no holder") }
        for (key, entry) in index.contents {
            if runtimes[entry.holder] == nil { found.append("content \(key.content) names a closed window") }
            if entry.phase == .creating, creations[key]?.generation != entry.generation {
                found.append("content \(key.content) awaits no creation")
            }
            if entry.phase != .creating, entry.page.flatMap({ index.pages[$0] }) == nil {
                found.append("content \(key.content) has no page")
            }
        }
        for key in creations.keys where index.contents[key]?.phase != .creating {
            found.append("creation of \(key.content) has no reservation")
        }
        for record in closedWindows where runtimes[record.window] != nil {
            found.append("window \(record.window) is open and recorded as closed")
        }
        return found.sorted()
    }
}

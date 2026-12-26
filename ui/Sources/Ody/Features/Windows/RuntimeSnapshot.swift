import Foundation
import OdyDomain

package struct RuntimeSnapshot: Encodable, Sendable {
    package struct Context: Encodable, Sendable {
        package let context: ContextID
        package let hasBrowser: Bool
        package let contentCount: Int
        package let peekCount: Int
        package let contents: [ContentID: PageID]?
        package let peeks: [UUID: PageID]?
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
    package let privateEntries: Int
    package let pages: Int
    package let consumers: Int
    package let detachedConsumers: Int
    package let pendingCreations: Int
    package let failedCreations: Int
    package let closingPages: Int
    package let closingGroups: Int
    package let deferredHandoffs: Int
    package let leaveChecksQueued: Int
    package let isLeavingForQuit: Bool
    package let leaveCoversEveryPage: Bool
    package let isShuttingDown: Bool
    package let closedWindows: [ClosedWindowRecord]
    package let violations: [String]
}

extension WindowCoordinator {
    package var snapshot: RuntimeSnapshot {
        let shown = windows.compactMap { runtimes[$0] }.map { runtime in
            RuntimeSnapshot.Window(
                window: runtime.id, kind: runtime.kind, isClosing: runtime.isClosing,
                contexts: runtime.owners.values.sorted { "\($0.context)" < "\($1.context)" }.map(context))
        }
        let open = index.contents.filter { !$0.key.context.isPrivate }
        let entries = open.sorted { "\($0.key.content)" < "\($1.key.content)" }.map {
            RuntimeSnapshot.Entry(
                context: $0.key.context, content: $0.key.content, holder: $0.value.holder,
                generation: $0.value.generation, phase: $0.value.phase, page: $0.value.page)
        }
        return RuntimeSnapshot(
            windows: shown, entries: entries, privateEntries: index.contents.count - open.count,
            pages: index.pages.count, consumers: subscriptions.count,
            detachedConsumers: subscriptions.keys.count { index.pages[$0] == nil },
            pendingCreations: creations.count, failedCreations: failures.count, closingPages: closingPages.count,
            closingGroups: closingGroups.count, deferredHandoffs: deferredHandoffs.count,
            leaveChecksQueued: leaveChecks.queued, isLeavingForQuit: isLeavingForQuit,
            leaveCoversEveryPage: leaveCoversEveryPage, isShuttingDown: isShuttingDown,
            closedWindows: closedWindows, violations: violations)
    }

    private func context(_ owner: WindowContextController<Engine>) -> RuntimeSnapshot.Context {
        let isPrivate = owner.context.isPrivate
        return RuntimeSnapshot.Context(
            context: owner.context, hasBrowser: owner.browser != nil, contentCount: owner.contents.count,
            peekCount: owner.peeks.count, contents: isPrivate ? nil : owner.contents.mapValues(\.id),
            peeks: isPrivate
                ? nil : Dictionary(uniqueKeysWithValues: owner.peeks.map { ($0.key.rawValue, $0.value.id) }))
    }
}

import OdyDomain
import OdyIdentity

package struct SessionClaims: Equatable, Sendable {
    package enum Resolution: String, Equatable, Sendable, Codable {
        case bound
        case retired
    }

    private struct Slot: Hashable {
        let context: ContextID
        let session: TabSessionID
        let window: WindowID?
    }

    package private(set) var pending: [ContentKey: SessionLink] = [:]
    package private(set) var obsolete: [ContentKey] = []
    private var resolved: [ContextID: [TabSessionID: Resolution]] = [:]

    package init(_ records: [ContextRecords], current: UInt64) {
        var slots: [Slot: [(key: ContentKey, link: SessionLink)]] = [:]
        for record in records where !record.context.isPrivate {
            for content in record.tabs.values.flatMap(\.contents) {
                guard let link = content.session, link.generation < current else { continue }
                let slot = Slot(context: record.context, session: link.session, window: link.window)
                slots[slot, default: []].append((ContentKey(context: record.context, content: content.id), link))
            }
        }
        for entries in slots.values {
            let ordered = entries.sorted { Self.precedes($0, $1) }
            pending[ordered[0].key] = ordered[0].link
            obsolete += ordered.dropFirst().map(\.key)
        }
        obsolete.sort { "\($0.content)" < "\($1.content)" }
    }

    package func match(_ session: TabSessionID, in context: ContextID, for window: WindowID) -> ContentKey? {
        let held = pending.filter { $0.key.context == context && $0.value.session == session }
            .map { (key: $0.key, link: $0.value) }.sorted { Self.precedes($0, $1) }
        return (held.first { $0.link.window == window } ?? held.first)?.key
    }

    package func resolution(of session: TabSessionID, in context: ContextID) -> Resolution? {
        resolved[context]?[session]
    }

    package func isHeld(_ session: TabSessionID, outside context: ContextID) -> Bool {
        pending.contains { $0.key.context != context && $0.value.session == session }
            || resolved.contains { $0.key != context && $0.value[session] != nil }
    }

    package func captured(for window: WindowID, in context: ContextID) -> [ContentKey] {
        pending.filter { $0.key.context == context && $0.value.window == window }.map(\.key)
            .sorted { "\($0.content)" < "\($1.content)" }
    }

    package func isPending(_ key: ContentKey) -> Bool { pending[key] != nil }

    package mutating func resolve(_ key: ContentKey, as resolution: Resolution) {
        guard let link = pending.removeValue(forKey: key) else { return }
        resolved[key.context, default: [:]][link.session] = resolution
    }

    package mutating func dismissObsolete() {
        obsolete = []
    }

    private static func precedes(
        _ first: (key: ContentKey, link: SessionLink), _ second: (key: ContentKey, link: SessionLink)
    ) -> Bool {
        first.link.generation != second.link.generation
            ? first.link.generation > second.link.generation
            : "\(first.key.content)" < "\(second.key.content)"
    }
}

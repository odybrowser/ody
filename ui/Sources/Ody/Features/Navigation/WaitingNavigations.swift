import Foundation
import OdyIdentity

package struct WaitingNavigation: Equatable, Sendable {
    package enum Request: Equatable, Sendable { case creation, handoff }

    package let url: URL
    package let request: Request
}

@MainActor
package final class WaitingNavigations {
    private struct Entry {
        let navigation: WaitingNavigation
        let window: WindowID
    }

    private var entries: [ContentID: Entry] = [:]

    package init() {}

    package func hold(
        _ url: URL, for content: ContentID, in window: WindowID, until request: WaitingNavigation.Request
    ) {
        entries[content] = Entry(navigation: WaitingNavigation(url: url, request: request), window: window)
    }

    @discardableResult
    package func take(_ content: ContentID) -> WaitingNavigation? {
        entries.removeValue(forKey: content)?.navigation
    }

    package func take(_ content: ContentID, requestedBy windows: [WindowID]) -> WaitingNavigation? {
        guard let entry = entries[content], windows.contains(entry.window) else { return nil }
        return take(content)
    }

    package func drop(_ content: ContentID, in window: WindowID) {
        if entries[content]?.window == window { entries[content] = nil }
    }

    package func left(_ contents: some Sequence<ContentID>, in window: WindowID) {
        for content in contents {
            guard let entry = entries[content], entry.window == window, entry.navigation.request == .handoff else {
                continue
            }
            entries[content] = nil
        }
    }

    package func closed(_ window: WindowID) {
        entries = entries.filter { $0.value.window != window }
    }

    package func count(in window: WindowID) -> Int {
        entries.values.count { $0.window == window }
    }
}

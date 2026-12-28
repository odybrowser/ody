import Foundation
import OdyIdentity

@MainActor
package final class WindowWaitingNavigations {
    private let window: WindowID
    private let all: WaitingNavigations

    package init(window: WindowID, all: WaitingNavigations) {
        self.window = window
        self.all = all
    }

    package var count: Int { all.count(in: window) }

    package func hold(_ url: URL, for content: ContentID, until request: WaitingNavigation.Request) {
        all.hold(url, for: content, in: window, until: request)
    }

    package func cancel(_ content: ContentID) {
        all.take(content)
    }

    package func created(_ content: ContentID, requesters: [WindowID]) -> URL? {
        all.take(content, requestedBy: requesters)?.url
    }

    package func took(_ content: ContentID) -> URL? {
        guard let waiting = all.take(content), waiting.request == .handoff else { return nil }
        return waiting.url
    }

    package func forget(_ content: ContentID) {
        all.drop(content, in: window)
    }

    package func presentationChanged(_ change: PresentationChange) {
        let kept = Set(change.current?.contents ?? [])
        all.left((change.previous?.contents ?? []).filter { !kept.contains($0) }, in: window)
    }

    package func windowClosed() {
        all.closed(window)
    }
}

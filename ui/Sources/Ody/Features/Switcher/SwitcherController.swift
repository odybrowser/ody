import Foundation
import Observation
import OdyIdentity

@MainActor
package protocol SwitcherHost: AnyObject {
    var recentItems: [ContentID] { get }
    var current: ContentID? { get }

    func switcherWillOpen()
    func switcherEnded()
    func show(_ content: ContentID)
    func closeFromSwitcher(_ content: ContentID)
}

@MainActor
@Observable
package final class SwitcherController {
    @ObservationIgnored package weak var host: (any SwitcherHost)?
    package private(set) var switcher: RecentSwitcher?

    package init() {}

    package func cycle(_ target: RecentSwitcher.Target) {
        guard let host else { return }
        host.switcherWillOpen()
        guard switcher == nil,
            let opened = RecentSwitcher(items: host.recentItems, current: host.current, target: target)
        else { return }
        switcher = opened
    }

    package func dismiss(selecting content: ContentID? = nil) {
        guard switcher != nil else { return }
        switcher = nil
        host?.switcherEnded()
        if let content { host?.show(content) }
    }

    package func complete(selecting: Bool) {
        dismiss(selecting: selecting ? switcher?.focused : nil)
    }

    package func focus(_ item: ContentID) {
        switcher?.focus(item)
    }

    package func focusAdjacent(_ offset: Int) {
        switcher?.focusAdjacent(offset)
    }

    package func closeFocused() {
        if let focused = switcher?.focused { host?.closeFromSwitcher(focused) }
    }

    package func closed(_ content: ContentID) {
        guard switcher != nil, let host else { return }
        let items = host.recentItems.filter { $0 != content }
        if items.isEmpty { dismiss() } else { switcher?.update(items: items) }
    }
}

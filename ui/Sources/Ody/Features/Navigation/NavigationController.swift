import Foundation

@MainActor
package final class NavigationController: CommandHandling {
    package weak var host: (any NavigationHost)?
    package let waiting: WindowWaitingNavigations

    package init(waiting: WindowWaitingNavigations) {
        self.waiting = waiting
    }

    package func canGoBack(_ target: (any NavigationTarget)?) -> Bool {
        guard let target else { return false }
        return target.canGoBack || host?.canReturnToOpener(from: target.page) == true
    }

    package func goBack(_ target: (any NavigationTarget)?) {
        guard let target else { return }
        if target.canGoBack { return target.perform(.back) }
        host?.returnToOpener(from: target.page)
    }

    package func state(of command: NavigationCommand) -> CommandState {
        guard let host else { return .disabled }
        let target = host.destination
        switch command {
        case .back: return .enabled(canGoBack(target))
        case .forward: return .enabled(target?.canGoForward ?? false)
        case .stop: return .enabled(target?.isLoading ?? false)
        case .zoom(let step): return .enabled(target.map { canZoom(step, $0) } ?? false)
        case .savePage, .print: return .enabled(target != nil)
        case .clearCacheAndRefresh, .clearCookiesAndRefresh:
            return CommandState(isEnabled: target != nil, isHidden: target == nil)
        case .share: return .enabled(AddressSharing.allows(target?.address))
        case .viewSource: return .enabled(target?.address != nil)
        case .cast: return .enabled(target?.canCast ?? false)
        case .copyURL, .copyURLAsMarkdown: return .enabled(host.hasAddress)
        case .copyURLAsQuote: return .enabled(host.hasAddress && target?.selectedText.isEmpty == false)
        case .reload, .forceReload, .viewHistory: return .enabled
        }
    }

    package func perform(_ command: NavigationCommand) {
        guard let host else { return }
        let target = host.destination
        switch command {
        case .back: goBack(target)
        case .forward: target?.perform(.forward)
        case .reload: reload(target)
        case .forceReload: reload(target, bypassingCache: true)
        case .clearCacheAndRefresh: target?.perform(.reloadBypassingCache)
        case .clearCookiesAndRefresh: target?.perform(.clearCookiesAndRefresh)
        case .stop: target?.perform(.stop)
        case .zoom(let step): if let target { zoom(step, target) }
        case .viewSource:
            if let address = target?.address, let source = URL(string: "view-source:" + address.absoluteString) {
                host.open(source)
            }
        case .viewHistory: if let history = URL(string: "chrome://history/") { host.open(history) }
        case .savePage: target?.perform(.save)
        case .print: target?.perform(.print)
        case .cast: target?.perform(.cast)
        case .share: if let address = target?.address { host.share(address) }
        case .copyURL: host.copyAddress(.plain)
        case .copyURLAsMarkdown: host.copyAddress(.markdown)
        case .copyURLAsQuote: host.copyAddress(.quote)
        }
    }

    package func reload(_ target: (any NavigationTarget)?, bypassingCache: Bool = false) {
        guard let target else { return }
        target.perform(bypassingCache ? .reloadBypassingCache : .reload)
        host?.reloaded(target.page)
    }

    private func canZoom(_ step: ZoomStep, _ target: any NavigationTarget) -> Bool {
        let state = ZoomState(factor: target.zoomFactor)
        return switch step {
        case .in: !state.isAtMax
        case .out: !state.isAtMin
        case .reset: !state.isActualSize || target.isScaled
        }
    }

    private func zoom(_ step: ZoomStep, _ target: any NavigationTarget) {
        var state = ZoomState(factor: target.zoomFactor)
        switch step {
        case .in:
            state.zoomIn()
            target.setZoomFactor(state.factor)
        case .out:
            state.zoomOut()
            target.setZoomFactor(state.factor)
        case .reset:
            state = ZoomState()
            target.resetZoom()
        }
        host?.announceZoom(state.percent, on: target.page)
    }
}

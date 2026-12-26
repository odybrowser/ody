import AppKit
import OdyApplication

@MainActor
final class LegacyNavigationCommands: CommandHandling {
    weak var model: WindowModel?

    func state(of command: NavigationCommand) -> CommandState {
        guard let model else { return .disabled }
        let page = model.frontPage
        switch command {
        case .back: return .enabled(model.canGoBack(page))
        case .forward: return .enabled(page?.canGoForward ?? false)
        case .stop: return .enabled(page?.isLoading ?? false)
        case .zoom(let step): return .enabled(model.canZoom(step.legacy))
        case .savePage, .print: return .enabled(page != nil)
        case .clearCacheAndRefresh, .clearCookiesAndRefresh:
            return CommandState(isEnabled: page != nil, isHidden: page == nil)
        case .share: return .enabled(WindowModel.canShare(page?.url))
        case .viewSource: return .enabled(page?.url != nil)
        case .cast: return .enabled(page?.canCast ?? false)
        case .copyURL, .copyURLAsMarkdown: return .enabled(model.address != nil)
        case .copyURLAsQuote: return .enabled(model.address != nil && page?.selectedText.isEmpty == false)
        case .reload, .forceReload, .viewHistory: return .enabled
        }
    }

    func perform(_ command: NavigationCommand) {
        guard let model else { return }
        let page = model.frontPage
        switch command {
        case .back: model.goBack(page)
        case .forward: page?.goForward()
        case .reload: page?.reload()
        case .forceReload, .clearCacheAndRefresh: page?.reloadBypassingCache()
        case .clearCookiesAndRefresh: page?.clearCookiesAndRefreshPage()
        case .stop: page?.stopLoading()
        case .zoom(let step): model.zoom(step.legacy)
        case .viewSource: model.viewSource()
        case .viewHistory: model.viewHistory()
        case .savePage: page?.savePage()
        case .print: page?.print()
        case .cast: page?.cast()
        case .share: share(page?.url, in: model.window)
        case .copyURL: model.copyCurrentURLs()
        case .copyURLAsMarkdown: model.copyCurrentURLs(asMarkdown: true)
        case .copyURLAsQuote: model.copyCurrentURLAsQuote()
        }
    }

    private func share(_ url: URL?, in window: NSWindow?) {
        guard let url, let view = window?.contentView else { return }
        let top = view.isFlipped ? view.bounds.minY : view.bounds.maxY - 1
        NSSharingServicePicker(items: [url]).show(
            relativeTo: NSRect(x: view.bounds.midX, y: top, width: 1, height: 1), of: view, preferredEdge: .minY)
    }
}

@MainActor
final class LegacyFindCommands: CommandHandling {
    weak var model: WindowModel?

    func state(of command: FindCommand) -> CommandState {
        guard let model, model.frontPage != nil else { return .disabled }
        switch command {
        case .show: return .enabled
        case .next, .previous: return .enabled(model.isFindInPageVisible)
        case .useSelection: return .enabled(model.canUseSelectionForFind)
        }
    }

    func perform(_ command: FindCommand) {
        switch command {
        case .show: model?.beginFindInPage()
        case .next: model?.findNext(forward: true)
        case .previous: model?.findNext(forward: false)
        case .useSelection: model?.useSelectionForFind()
        }
    }
}

extension ZoomStep {
    var legacy: ZoomActionType {
        switch self {
        case .reset: .reset
        case .in: .in
        case .out: .out
        }
    }
}

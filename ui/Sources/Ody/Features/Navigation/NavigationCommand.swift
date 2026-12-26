package enum ZoomStep: Hashable, Sendable, Codable { case reset, `in`, out }

package enum NavigationCommand: Hashable, Sendable, Codable {
    case back, forward, reload, forceReload, clearCacheAndRefresh, clearCookiesAndRefresh, stop
    case zoom(ZoomStep)
    case viewSource, viewHistory, savePage, print, cast, share
    case copyURL, copyURLAsMarkdown, copyURLAsQuote
}

package enum FindCommand: Hashable, Sendable, Codable { case show, next, previous, useSelection }

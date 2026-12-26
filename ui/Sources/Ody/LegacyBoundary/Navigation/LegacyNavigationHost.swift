import AppKit
import ODK
import OdyApplication
import OdyDomain

@MainActor
final class LegacyNavigationHost: NavigationHost {
    weak var model: WindowModel?

    var destination: (any NavigationTarget)? { model?.frontPage.map(PageNavigationTarget.init) }
    var hasAddress: Bool { model?.address != nil }

    func canReturnToOpener(from page: PageID) -> Bool {
        model?.canReturnToOpener(fromPage: page.rawValue) ?? false
    }

    func returnToOpener(from page: PageID) {
        model?.returnToOpener(fromPage: page.rawValue)
    }

    func open(_ address: URL) {
        model?.newTab(address)
    }

    func copyAddress(_ form: AddressCopy) {
        switch form {
        case .plain: model?.copyCurrentURLs()
        case .markdown: model?.copyCurrentURLs(asMarkdown: true)
        case .quote: model?.copyCurrentURLAsQuote()
        }
    }

    func share(_ address: URL) {
        guard let view = model?.window?.contentView else { return }
        let top = view.isFlipped ? view.bounds.minY : view.bounds.maxY - 1
        NSSharingServicePicker(items: [address]).show(
            relativeTo: NSRect(x: view.bounds.midX, y: top, width: 1, height: 1), of: view, preferredEdge: .minY)
    }

    func announceZoom(_ percent: Int, on page: PageID) {
        model?.present(.zoomChanged("\(percent)%"), at: .windowContent(page.rawValue))
    }
}

extension SiteSettingsController {
    func attach(_ model: WindowModel) {
        subject = { [weak model] in
            guard let model, let page = model.frontPage, let context = model.siteContext else { return nil }
            return Subject(page: page, context: context)
        }
        showDetails = { [weak model] in model?.openAllSiteSettings() }
        adBlocker = model.adBlocker
        previews = { [weak model] in model?.sidebarContext == .global ? model?.previewPreferences : nil }
    }
}

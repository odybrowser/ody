import AppKit
import ODK
import Observation
import OdyApplication
import OdyDomain

@MainActor
@Observable
final class PageSaving {
    private var settled: [ContentID: String] = [:]
    @ObservationIgnored var focused: (ContentID) -> Void = { _ in }
    @ObservationIgnored var settlesSignIn: (ContentID, URL?) -> Bool = { _, _ in false }
    @ObservationIgnored private let records: WindowRecords
    @ObservationIgnored private let selection: WindowSelection
    @ObservationIgnored private let pages: WindowPages
    @ObservationIgnored private let favicons: SavedFavicons
    @ObservationIgnored private let locks: PageLocks

    init(
        records: WindowRecords, selection: WindowSelection, pages: WindowPages, favicons: SavedFavicons,
        locks: PageLocks
    ) {
        self.records = records
        self.selection = selection
        self.pages = pages
        self.favicons = favicons
        self.locks = locks
    }

    func installed(_ page: any Page, for content: ContentID) {
        save(page, for: content)
        observe(page, for: content)
    }

    func forget(_ content: ContentID) {
        settled[content] = nil
    }

    func title(of content: ContentID) -> String {
        guard let tab = records.tab(holding: content), let record = tab.contents[id: content] else { return "" }
        let custom = tab.isSplit ? nil : tab.customTitle
        guard let url = leftAddress(of: content), let page = pages.contents[content] else {
            return custom ?? Self.savedTitle(of: record)
        }
        let known = settled[content] ?? Self.settledTitle(of: page)
        let live =
            custom ?? known.map { TidyTitleRules.bundled.tidyTitle($0, at: url) ?? $0 } ?? url.host()
            ?? url.absoluteString
        return records.isFavorite(content) || tab.isSplit ? live : "/ " + live
    }

    func leftAddress(of content: ContentID) -> URL? { leftAddress(of: content, page: pages.contents[content]) }

    func liveLeftAddress(of content: ContentID) -> URL? { leftAddress(of: content, page: pages.live(content)) }

    func updateLock(of page: any Page, for content: ContentID) {
        let saved = records.content(content)?.address
        locks.update(
            PageID(page.id), committed: page.committedURL, initial: saved,
            saved: records.keepsAddress(content) ? saved : nil)
    }

    static func savedTitle(of content: Content) -> String {
        content.address.flatMap {
            TidyTitleRules.bundled.tidyTitle(content.title.isEmpty ? nil : content.title, at: $0)
        }
            ?? (content.title.isEmpty ? content.address?.host() ?? "Untitled" : content.title)
    }

    private func leftAddress(of content: ContentID, page: (any Page)?) -> URL? {
        guard records.keepsAddress(content), let url = page?.url, records.content(content)?.isAt(url) == false
        else { return nil }
        return url
    }

    private func observe(_ page: any Page, for content: ContentID) {
        let identity = ObjectIdentifier(page)
        withObservationTracking {
            _ = page.title
            _ = page.url
            _ = page.committedURL
            _ = page.favicon
            _ = page.isLoading
            _ = page.navigationResult
            _ = page.hasFocus
        } onChange: { [weak self] in
            let selections = MainActor.assumeIsolated { self?.selection.count }
            Task { @MainActor [weak self] in
                guard let self, let page = pages.contents[content], ObjectIdentifier(page) == identity else {
                    return
                }
                save(page, for: content)
                if page.hasFocus, pages.presents(content), selections == selection.count { focused(content) }
                observe(page, for: content)
            }
        }
    }

    private static func settledTitle(of page: any Page) -> String? {
        guard page.url != nil, !page.isLoading, page.navigationResult == .loaded, !page.title.isEmpty else {
            return nil
        }
        return page.title
    }

    private func save(_ page: any Page, for content: ContentID) {
        updateLock(of: page, for: content)
        if settlesSignIn(content, page.url) { return }
        guard let store = records.store(holding: content) else { return }
        let title = Self.settledTitle(of: page)
        _ = try? store.commit(.reportPage(content, title: title, address: page.url))
        if leftAddress(of: content, page: page) != nil {
            if let title { settled[content] = title }
        } else {
            settled[content] = nil
        }
        guard !store.context.isPrivate else { return }
        let favicon = page.favicon
        let keeps = records.keepsAddress(content)
        guard favicon != nil || (page.navigationResult == .loaded && !keeps) else { return }
        guard takesFavicon(content, keeps: keeps, from: page) else { return }
        favicons.set(favicon, for: content)
    }

    private func takesFavicon(_ content: ContentID, keeps: Bool, from page: any Page) -> Bool {
        guard keeps, let record = records.content(content), let saved = record.address, let url = page.url else {
            return true
        }
        let hasSaved = favicons.image(for: content) != nil
        return hasSaved && page.canGoBack ? record.isAt(url) : saved.host() == url.host()
    }
}

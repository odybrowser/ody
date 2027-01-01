import Foundation
import ODK
import OdyLiveFolders

enum FeedReader {
    @MainActor
    static func read(_ folder: LiveFolder, in context: any BrowserContext, at now: Date = .now) async throws
        -> LiveFolderRead
    {
        guard let address = folder.address else { throw LiveFolderError.notAFeed }
        try Task.checkCancellation()
        guard let response = await context.loadDocument(at: FeedAddress.read(address)),
            (200..<300).contains(response.status), !response.body.isEmpty
        else { throw LiveFolderError.unavailable }
        try Task.checkCancellation()
        let feed = try await parse(response.body, from: response.url)
        return LiveFolderRead(
            listing: .items(feed.items(limit: folder.itemLimit, age: folder.maxAge, at: now)), title: feed.title,
            site: feed.site, offered: Set(feed.entries.map(\.url)))
    }

    static func parse(_ body: Data, from address: URL) async throws -> Feed {
        let options: XMLNode.Options = [.nodeLoadExternalEntitiesNever]
        guard let text = FeedMarkup.text(body).map({ Data($0.utf8) }),
            let document = (try? XMLDocument(data: text, options: options))
                ?? (try? XMLDocument(data: text, options: options.union(.documentTidyXML))),
            let root = document.rootElement(), let kind = root.localName, ["rss", "feed", "RDF"].contains(kind)
        else { throw LiveFolderError.notAFeed }
        let atom = kind == "feed"
        let head = atom ? root : first("channel", in: root) ?? root
        var feed = Feed()
        feed.title = first("title", in: head).flatMap(\.stringValue).map(FeedText.plain).flatMap {
            $0.isEmpty ? nil : String($0.prefix(80))
        }
        feed.site = link(of: head, atom: atom, relativeTo: address)
        let entries = children(named: atom ? "entry" : "item", of: root) + children(named: "item", of: head)
        feed.entries = entries.compactMap { entry in
            guard let url = link(of: entry, atom: atom, relativeTo: address) else { return nil }
            let title = first("title", in: entry).flatMap(\.stringValue).map(FeedText.plain) ?? ""
            let date = ["updated", "published", "pubDate", "date"].lazy
                .compactMap { first($0, in: entry)?.stringValue.flatMap(FeedText.date) }.first
            return FeedEntry(url: url, title: title.isEmpty ? url.absoluteString : title, date: date)
        }
        return feed
    }

    private static func children(named name: String, of element: XMLElement) -> [XMLElement] {
        (element.children ?? []).compactMap { $0 as? XMLElement }.filter { $0.localName == name }
    }

    private static func first(_ name: String, in element: XMLElement) -> XMLElement? {
        children(named: name, of: element).first
    }

    private static func link(of element: XMLElement, atom: Bool, relativeTo address: URL) -> URL? {
        let links = children(named: "link", of: element)
        guard atom else {
            let permalinks = children(named: "guid", of: element).filter {
                $0.attribute(forName: "isPermaLink")?.stringValue != "false"
            }
            return (links + permalinks).lazy.compactMap { link in
                link.stringValue.flatMap { FeedAddress.link($0, relativeTo: base(of: link, under: address)) }
            }.first
        }
        func relation(_ link: XMLElement) -> String { link.attribute(forName: "rel")?.stringValue ?? "alternate" }
        let pages = links.filter { relation($0) == "alternate" } + links.filter { relation($0) != "alternate" }
        return pages.lazy.compactMap { link in
            link.attribute(forName: "href")?.stringValue.flatMap {
                FeedAddress.link($0, relativeTo: base(of: link, under: address))
            }
        }.first
    }

    private static func base(of element: XMLElement, under address: URL) -> URL {
        var path: [XMLElement] = []
        var node: XMLNode? = element
        while let current = node as? XMLElement {
            path.append(current)
            node = current.parent
        }
        return path.reversed().reduce(address) { base, element in
            element.attribute(forName: "xml:base")?.stringValue.flatMap { FeedAddress.link($0, relativeTo: base) }
                ?? base
        }
    }
}

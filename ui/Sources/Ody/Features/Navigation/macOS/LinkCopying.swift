import AppKit
import ODK
import OdyApplication
import OdyDomain
import OdyIdentity

@MainActor
final class LinkCopying {
    var toast: (ToastMessage, Toast.Location) -> Void = { _, _ in }
    private let records: WindowRecords
    private let selection: WindowSelection
    private let pages: WindowPages
    private let front: WindowFront
    private let peeks: WindowPeeks
    private let picks: SidebarPicks

    init(
        records: WindowRecords, selection: WindowSelection, pages: WindowPages, front: WindowFront,
        peeks: WindowPeeks, picks: SidebarPicks
    ) {
        self.records = records
        self.selection = selection
        self.pages = pages
        self.front = front
        self.peeks = peeks
        self.picks = picks
    }

    func address(of content: ContentID) -> URL? { pages.live(content)?.url ?? records.content(content)?.address }

    func title(of content: ContentID) -> String { pages.live(content)?.title ?? records.content(content)?.title ?? "" }

    func copyCurrent(asMarkdown: Bool = false) {
        let rows = peeks.front == nil ? picks.tabs.flatMap { records.tab($0)?.contents.ids.elements ?? [] } : []
        guard rows.isEmpty else { return copy(rows, asMarkdown: asMarkdown, toast: true) }
        let saved = selection.current.flatMap { records.content($0)?.title }
        let title = asMarkdown ? front.page?.title ?? saved ?? "" : nil
        copy([(title, front.address)], toastOn: front.page?.id)
    }

    func copyCurrentAsQuote() {
        guard let page = front.page, let address = front.address else { return }
        let text = page.selectedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, let url = address.withTrackingRemoved.url.withTextFragment(quoting: text) else { return }
        let marks = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "“‘”’'\""))
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(
            "\"\(text.trimmingCharacters(in: marks))\"\n\n\(url.absoluteString)", forType: .string)
        toast(.copiedQuote, .windowContent(page.id))
    }

    func copy(_ content: ContentID) {
        let shown = selection.presented.contains(content)
        copy([(nil, address(of: content))], toastOn: shown ? pages.contents[content]?.id : nil, toast: shown)
    }

    func copy(_ page: any Page) { copy([(nil, page.url)], toastOn: page.id) }

    func copy(_ contents: [ContentID], asMarkdown: Bool = false, toast: Bool = false) {
        copy(
            contents.map { (asMarkdown ? title(of: $0) : nil, address(of: $0)) }, toastOn: front.page?.id,
            toast: toast)
    }

    func copyAll(in folder: FolderID, asMarkdown: Bool = false) {
        guard let store = records.store(holding: ItemID.folder(folder)) else { return }
        let contents = store.records.tabs(under: .folder(folder)).flatMap {
            store.tab($0)?.contents.ids.elements ?? []
        }
        copy(contents, asMarkdown: asMarkdown, toast: true)
    }

    private func copy(_ items: [(title: String?, url: URL?)], toastOn page: UUID?, toast shows: Bool = true) {
        let items = items.compactMap { item in item.url.map { (title: item.title, result: $0.withTrackingRemoved) } }
        guard let first = items.first else { return }
        NSPasteboard.general.clearContents()
        if items.count == 1, first.title == nil {
            NSPasteboard.general.writeObjects([first.result.url as NSURL])
            NSPasteboard.general.setString(first.result.url.absoluteString, forType: .string)
        } else {
            let bullet = items.count == 1 ? "" : "- "
            let lines = items.map { item in
                let url = item.result.url.absoluteString
                return item.title.map { "\(bullet)[\($0)](\(url))" } ?? url
            }
            NSPasteboard.general.setString(lines.joined(separator: "\n"), forType: .string)
        }
        guard shows else { return }
        toast(
            .copyTabURL(trackingRemoved: items.contains { $0.result.trackingRemoved }, count: items.count),
            page.map { .windowContent($0) } ?? .window)
    }
}

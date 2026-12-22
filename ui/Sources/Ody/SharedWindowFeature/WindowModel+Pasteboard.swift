import AppKit
import DevKit

extension WindowModel {
    func copyCapture(_ png: Data?, for pageID: UUID) {
        let copied =
            png.map {
                NSPasteboard.general.clearContents()
                return NSPasteboard.general.setData($0, forType: .png)
            } ?? false
        present(.capture(copied ? "Copied Image" : "Couldn’t copy capture"), at: .windowContent(pageID))
    }

    /// As Arc's `copyCurrentURLs`: a Peek's page first, then several selected rows together, else the page in front
    /// as it is now, without its trackers and with its toast on that page. As Markdown, as seen in Arc:
    /// `[title](URL)` as plain text alone, the title as the page has it.
    func copyCurrentURLs(asMarkdown: Bool = false) {
        let rows = peek == nil ? multiSelectedTabIDs : []
        guard rows.isEmpty else { return copyURLs(of: rows, asMarkdown: asMarkdown, toast: true) }
        let title = asMarkdown ? frontPage?.title ?? selectedTab?.title ?? "" : nil
        copy([(title, address)], toastOn: frontPage?.id)
    }

    /// As Arc's Copy URL as Quote up to where its Shared Quote service takes over: the quote, an empty line and
    /// the tracker-free URL with a text fragment, as plain text alone. Ody's own: the toast comes with this text,
    /// where Arc's waits for the service's link.
    func copyCurrentURLAsQuote() {
        guard let page = frontPage, let address else { return }
        let text = page.selectedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, let url = address.withTrackingRemoved.url.withTextFragment(quoting: text) else { return }
        let marks = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "“‘”’'\""))
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(
            "\"\(text.trimmingCharacters(in: marks))\"\n\n\(url.absoluteString)", forType: .string)
        present(.copiedQuote, at: .windowContent(page.id))
    }

    /// A split's pane from its bar and a tab's Copy Link. As seen in Arc, a tab that isn't shown gets no toast.
    func copyURL(of tabID: UUID) {
        let shown = presentedTabIDs.contains(tabID)
        copy([(nil, liveURL(of: tabID))], toastOn: shown ? pages[tabID]?.id : nil, toast: shown)
    }

    /// Site Controls' Copy URL, for the page the popover is on.
    func copyURL(of page: any Page) { copy([(nil, page.url)], toastOn: page.id) }

    /// As Arc's `canCopyItemURLs` for sharing, as seen there: a web address, and not this Mac's own.
    static func canShare(_ url: URL?) -> Bool {
        ["http", "https"].contains(url?.scheme) && url?.host() != "localhost"
    }

    /// As Arc's `copyItemURLs`. As seen in Arc's Copy Links: one line each in row order, as plain text, with no
    /// toast. Ody's own, as Arc's wasn't seen: ⇧⌘C's toast for several sits on the page in front.
    func copyURLs(of tabIDs: [UUID], asMarkdown: Bool = false, toast: Bool = false) {
        copy(
            tabIDs.map { (asMarkdown ? liveTitle(of: $0) : nil, liveURL(of: $0)) }, toastOn: frontPage?.id,
            toast: toast)
    }

    /// As Arc's Copy All Links: `allRecursiveChildrenIDs` with an address, in the sidebar's order with nested
    /// folders and splits flattened, through `copyItemURLs` with its toast.
    func copyAllLinks(in folderID: UUID, asMarkdown: Bool = false) {
        copyURLs(of: state.tree.tabs(under: folderID).map(\.id), asMarkdown: asMarkdown, toast: true)
    }

    /// As Arc's `copyArcInfo`, as seen there: its JSON object as plain text, keys sorted, with its toast. Ody's own:
    /// no `memberInfo` or `sentrySearchLink`, as Ody has no account or Sentry, and no `adkInfo`, which the engine
    /// doesn't report yet. An extension's entry is as Arc's field names suggest; none was seen.
    func copyInfo(profileCount: Int) {
        let bundle = Bundle.main.infoDictionary ?? [:]
        var model = [CChar](repeating: 0, count: 64)
        var size = model.count
        sysctlbyname("hw.model", &model, &size, nil, 0)
        let info: [String: Any] = [
            "odyVersion":
                "\(bundle["CFBundleShortVersionString"] as? String ?? "") (\(bundle["CFBundleVersion"] as? String ?? ""))",
            "deviceInfo": [
                "deviceId": String(cString: model),
                "osVersion": "MacOS \(ProcessInfo.processInfo.operatingSystemVersionString)",
            ],
            "extensions": extensions.map { ["name": $0.name, "version": $0.version] },
            "numProfiles": profileCount,
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: info, options: [.prettyPrinted, .sortedKeys])
        else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(String(decoding: data, as: UTF8.self), forType: .string)
        present(.copiedInfo, at: frontPage.map { .windowContent($0.id) } ?? .window)
    }

    /// As Arc's writer: one URL with no title as its `writeURL` does, a URL and the same as text; a title or
    /// several make plain text, line by line, and several with titles a Markdown list.
    private func copy(_ items: [(title: String?, url: URL?)], toastOn pageID: UUID?, toast: Bool = true) {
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
        guard toast else { return }
        present(
            .copyTabURL(trackingRemoved: items.contains { $0.result.trackingRemoved }, urls: items.map(\.result.url)),
            at: pageID.map { .windowContent($0) } ?? .window)
    }
}

import AppKit
import ODK

extension WindowModel {
    func copyCurrentURLs(asMarkdown: Bool = false) {
        let rows = peek == nil ? multiSelectedTabIDs : []
        guard rows.isEmpty else { return copyURLs(of: rows, asMarkdown: asMarkdown, toast: true) }
        let title = asMarkdown ? frontPage?.title ?? selectedTab?.title ?? "" : nil
        copy([(title, address)], toastOn: frontPage?.id)
    }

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

    func copyURL(of tabID: UUID) {
        let shown = presentedTabIDs.contains(tabID)
        copy([(nil, liveURL(of: tabID))], toastOn: shown ? pages[tabID]?.id : nil, toast: shown)
    }

    func copyURL(of page: any Page) { copy([(nil, page.url)], toastOn: page.id) }

    func copyURLs(of tabIDs: [UUID], asMarkdown: Bool = false, toast: Bool = false) {
        copy(
            tabIDs.map { (asMarkdown ? liveTitle(of: $0) : nil, liveURL(of: $0)) }, toastOn: frontPage?.id,
            toast: toast)
    }

    func copyAllLinks(in folderID: UUID, asMarkdown: Bool = false) {
        copyURLs(of: state.tree.tabs(under: folderID).map(\.id), asMarkdown: asMarkdown, toast: true)
    }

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
            "extensions": features.extensions.installed.map { ["name": $0.name, "version": $0.version] },
            "numProfiles": profileCount,
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: info, options: [.prettyPrinted, .sortedKeys])
        else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(String(decoding: data, as: UTF8.self), forType: .string)
        present(.copiedInfo, at: frontPage.map { .windowContent($0.id) } ?? .window)
    }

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

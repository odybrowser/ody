import AppKit
import ODK
import Observation
import OdyApplication
import OdyDomain

@MainActor
@Observable
final class WindowPages {
    private(set) var contents: [ContentID: any Page] = [:]
    private(set) var peeks: [PeekAnchor: any Page] = [:]
    private(set) var browsers: [ContextID: any Browser] = [:]
    var placeholders: [ContentID: NSImage] = [:]
    @ObservationIgnored var changed: () -> Void = {}
    @ObservationIgnored var installed: (any Page, ContentID) -> Void = { _, _ in }
    @ObservationIgnored var forgot: (ContentID) -> Void = { _ in }
    @ObservationIgnored var openedBrowser: (ContextID) -> Void = { _ in }
    @ObservationIgnored var peers: () -> [WindowPages] = { [] }
    @ObservationIgnored let runtime: PageRuntime
    @ObservationIgnored let records: WindowRecords
    @ObservationIgnored private let selection: WindowSelection

    init(runtime: PageRuntime, records: WindowRecords, selection: WindowSelection) {
        self.runtime = runtime
        self.records = records
        self.selection = selection
    }

    var window: WindowID { records.window }
    var shown: (any Page)? { selection.current.flatMap { contents[$0] } }
    var all: [any Page] { Array(contents.values) + Array(peeks.values) }

    var presented: [any Page] {
        let current = selection.current
        let shown = selection.presented
        return (shown.filter { $0 == current } + shown.filter { $0 != current }).compactMap { contents[$0] }
    }

    func live(_ content: ContentID) -> (any Page)? {
        contents[content] ?? records.key(of: content).flatMap { runtime.page(of: $0)?.page }
    }

    func page(_ id: UUID) -> (any Page)? {
        contents.values.first { $0.id == id } ?? peeks.values.first { $0.id == id }
    }

    func content(showing page: UUID) -> ContentID? { contents.first { $0.value.id == page }?.key }

    func anchor(of page: UUID) -> PeekAnchor? { peeks.first { $0.value.id == page }?.key }

    func placeholder(for content: ContentID) -> NSImage? {
        contents[content] == nil ? placeholders[content] : nil
    }

    func isHeld(_ content: ContentID) -> Bool {
        records.key(of: content).map { runtime.index.contents[$0] != nil } ?? false
    }

    func isCreating(_ content: ContentID) -> Bool {
        records.key(of: content).map { runtime.isCreating($0, for: window) } ?? false
    }

    func holder(of content: ContentID) -> WindowID? {
        guard let key = records.key(of: content), runtime.index.contents[key]?.page != nil else { return nil }
        return runtime.holder(of: key)
    }

    func presents(_ content: ContentID) -> Bool { selection.presented.contains(content) }

    func awaits(_ content: ContentID) -> Bool { selection.presented.contains(content) && contents[content] == nil }

    @discardableResult
    func ensure(_ content: ContentID, restoring session: PageSessionID? = nil, keepingFrame: Bool = true) -> Ensured? {
        records.key(of: content).map {
            runtime.ensure(
                $0, for: window, restoring: session.map { ClosedPageSessionID(rawValue: $0.rawValue) },
                keepingFrame: keepingFrame)
        }
    }

    func ensurePresented() {
        for content in selection.presented { ensure(content) }
    }

    func ensureBrowser(in context: ContextID) {
        if runtime.openBrowser(for: window, in: context) { openedBrowser(context) }
    }

    @discardableResult
    func release(_ content: ContentID) -> (any Page)? {
        if let key = records.key(of: content), runtime.isCreating(key, for: window) { runtime.cancelCreation(key) }
        forgot(content)
        guard let page = contents[content] else { return nil }
        runtime.unbind(PageID(page.id))
        return page
    }

    func drop(_ contents: [ContentID]) {
        for content in contents {
            placeholders[content] = nil
            release(content)?.drop()
        }
    }

    func handOff(_ content: ContentID) {
        guard let key = records.key(of: content),
            let heir = peers().first(where: { $0 !== self && $0.awaits(content) })
        else { return }
        runtime.ensure(key, for: heir.window, keepingFrame: false)
    }

    func leave(_ content: ContentID) -> Bool {
        guard peers().contains(where: { $0 !== self && $0.presents(content) }) else { return false }
        placeholders[content] = nil
        handOff(content)
        return true
    }

    func discard(_ page: any Page) {
        runtime.unbind(PageID(page.id))
        page.drop()
    }

    @discardableResult
    func install(_ page: any Page, for content: ContentID) -> Bool {
        guard let context = records.key(of: content)?.context,
            runtime.bind(EnginePage(page), as: .content(content), in: context, to: window)
        else {
            page.drop()
            return false
        }
        ensureBrowser(in: context)
        installed(page, content)
        return true
    }

    func reinstall(_ page: any Page, for content: ContentID) {
        guard runtime.rebind(PageID(page.id), as: .content(content)) else { return }
        if let context = records.key(of: content)?.context { ensureBrowser(in: context) }
        installed(page, content)
    }

    @discardableResult
    func bind(peek page: any Page, at anchor: PeekAnchor, in context: ContextID) -> Bool {
        guard runtime.bind(EnginePage(page), as: .peek(anchor), in: context, to: window) else {
            page.drop()
            return false
        }
        return true
    }

    func refresh() {
        var held: [ContentID: any Page] = [:]
        var previews: [PeekAnchor: any Page] = [:]
        var opened: [ContextID: any Browser] = [:]
        for owner in runtime.owners(of: window) {
            for (content, page) in owner.contents { held[content] = page.page }
            for (anchor, page) in owner.peeks { previews[anchor] = page.page }
            if let browser = owner.browser { opened[owner.context] = browser }
        }
        if browsers.mapValues(ObjectIdentifier.init) != opened.mapValues(ObjectIdentifier.init) { browsers = opened }
        if peeks.mapValues(ObjectIdentifier.init) != previews.mapValues(ObjectIdentifier.init) { peeks = previews }
        if contents.mapValues(ObjectIdentifier.init) != held.mapValues(ObjectIdentifier.init) {
            contents = held
            changed()
        }
    }
}

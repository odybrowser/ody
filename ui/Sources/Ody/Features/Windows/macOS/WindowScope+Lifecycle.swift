import AppKit
import ODK
import OdyApplication
import OdyDomain
import OdyIdentity

extension WindowScope {
    func open() {
        app.runtime.register(id, kind: kind, host: hosting)
        app.windows.add(self)
        ensureBrowsers()
    }

    func ensureBrowsers() {
        let contexts = little.map { [ContextID(profile: $0.profile, mode: .regular)] } ?? records.visible.map(\.context)
        for context in Set(contexts) { pages.ensureBrowser(in: context) }
        little?.listen(to: app.downloadEvents)
    }

    @discardableResult
    func beginClose() -> Bool { app.runtime.beginClose(id) }

    func cancelClose() {
        app.runtime.cancelClose(id)
        pages.ensurePresented()
    }

    func closeUnasked() {
        if app.runtime.mayCloseUnasked(id) { window?.close() } else { window?.performClose(nil) }
    }

    func close() {
        features.previews.windowClosing()
        _ = app.runtime.beginClose(id)
        features.focus.windowClosed()
        if kind == .regular { peeks.archiveAll() }
        features.savePrompts.windowClosed()
        features.extensions.closePopup()
        little?.end()
        libraryModel.end()
        features.peek.preview(nil)
        features.navigation.waiting.windowClosed()
        closed.end()
        archive.end()
        _ = app.runtime.finishClose(id)
        pages.refresh()
        app.windows.remove(id)
        retire()
        chrome.forget()
        app.scheduleCapture()
    }

    private func retire() {
        let stores = app.stores
        guard kind != .incognito else { return stores.closePrivate(window: id) }
        guard kind != .regular, !app.isQuitting else { return }
        for store in stores.regularStores where store.records.windows.contains(id) {
            let lists = store.records.membership.keys.filter { $0.container?.window == id }
            let tabs = kind == .little ? lists.flatMap { store.records.tabs(under: $0) } : []
            _ = try? store.commit([.archive(tabs, .manual, at: .now), .retireWindow(id)])
        }
        app.storage.closedWindows.forget(id)
    }

    func archiveLittlePages() {
        guard kind == .little, let space = records.ownSpace else { return }
        let contents = records.contents(in: space)
        guard !contents.isEmpty else { return }
        closing.archive(contents, named: UndoStrings.archiveTabs)
    }
}

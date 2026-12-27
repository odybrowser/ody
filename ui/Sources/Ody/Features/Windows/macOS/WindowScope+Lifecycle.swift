import AppKit
import ODK
import OdyApplication
import OdyDomain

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
        switch kind {
        case .incognito: stores.closePrivate(window: id)
        case .standalone, .little:
            for store in stores.regularStores where store.records.windows.contains(id) {
                _ = try? store.commit(.retireWindow(id))
            }
        case .regular: break
        }
    }

    func archiveLittlePages() {
        guard kind == .little, let space = records.ownSpace else { return }
        let contents = records.contents(in: space)
        guard !contents.isEmpty else { return }
        closing.archive(contents, named: UndoStrings.archiveTabs)
    }
}

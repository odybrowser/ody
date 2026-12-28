import Foundation
import ODK
import OdyApplication
import OdyIdentity

typealias PageRuntime = WindowCoordinator<ODKEngine>

@MainActor
final class ODKEngine: LiveEngine {
    let application: any BrowserApplication
    var pageBegan: (any ODK.Page) -> Void = { _ in }
    var pageEnded: (UUID) -> Void = { _ in }
    var intercept: (ODK.PageEvent, any ODK.Page) -> Bool = { _, _ in false }
    var asksToLeave: (UUID) -> Bool = { _ in false }

    init(_ application: any BrowserApplication) {
        self.application = application
    }

    func context(_ id: ContextID) -> any BrowserContext {
        application.browserContext(id: id.profile.rawValue, type: id.isPrivate ? .incognito : .normal)
    }

    func openBrowser(
        for window: WindowID, kind: WindowKind, in context: ContextID, claiming claim: CreatedBrowser.ID?
    ) -> any ODK.Browser {
        self.context(context).browser(
            windowID: window.rawValue, type: kind.usesPopupBrowser ? .popup : .normal, claiming: claim)
    }

    func events(of browser: any ODK.Browser) -> AsyncStream<ODK.BrowserEvent> { browser.events }

    func makePage(
        for window: WindowID, in context: ContextID, restoring handle: ClosedPageSessionID?
    ) async -> MadePage<EnginePage>? {
        let session = handle.map { PageSessionID(rawValue: $0.rawValue) }
        guard let made = await self.context(context).makePage(windowID: window.rawValue, restoring: session) else {
            return nil
        }
        return MadePage(page: EnginePage(made.page), restored: made.restored)
    }

    func events(of page: EnginePage) -> AsyncStream<ODK.PageEvent> { page.page.events }

    func signal(of event: ODK.PageEvent, from page: EnginePage) -> PageSignal {
        switch event {
        case .closed(let session): .closed(session.map { ClosedPageSessionID(rawValue: $0.rawValue) })
        case .closeCancelled: .closeCancelled
        case .movedToWindow(let window): .moved(WindowID(window))
        case .consumedKey(_, _, let type): type == .keyUp || asksToLeave(page.page.id) ? .other : .input
        case .interacted: asksToLeave(page.page.id) ? .other : .input
        default: .other
        }
    }

    func began(_ page: EnginePage) { pageBegan(page.page) }
    func ended(_ page: PageID) { pageEnded(page.rawValue) }
    func intercepts(_ event: ODK.PageEvent, from page: EnginePage) -> Bool { intercept(event, page.page) }

    func unclaimed(_ event: ODK.PageEvent, from page: EnginePage) {
        switch event {
        case .dialog(let dialog): if case .beforeUnload = dialog.kind { dialog.accept() }
        case .passwordSaveRequest(let request): request.respond(.cancel)
        case .creditCardInfoSaveRequest(let request): request.respond(save: false)
        case .addressEntrySaveRequest(let request): request.respond(save: false)
        default: break
        }
    }

    func askToLeave(_ windows: [WindowID]) async -> Bool {
        await application.askToLeave(windowIDs: windows.map(\.rawValue))
    }

    func cancelLeave(_ windows: [WindowID]) {
        application.cancelLeave(windowIDs: windows.map(\.rawValue))
    }

    func closeWindow(_ window: WindowID) {
        application.closeWindow(id: window.rawValue)
    }
}

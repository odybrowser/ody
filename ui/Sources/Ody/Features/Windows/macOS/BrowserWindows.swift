import AppKit
import ODK
import OdyApplication
import OdyIdentity

struct WindowRequest {
    var kind = WindowKind.regular
    var space: SpaceID?
    var profile: ProfileID?
    var source: WindowScope?
    var restoring: SavedWindow?
    var isEmpty = false
    var animation: WindowInitialAnimation?
    var claiming: CreatedBrowser?
    var little: LittleWindowState?
}

@MainActor
final class BrowserWindows {
    let app: ApplicationScope
    let incognitoDisabled: Bool
    private(set) var controllers: [BrowserWindowController] = []

    init(app: ApplicationScope, incognitoDisabled: Bool) {
        self.app = app
        self.incognitoDisabled = incognitoDisabled
    }

    var front: [WindowScope] {
        NSApplication.shared.orderedWindows.compactMap { window in
            controllers.first { $0.window === window }?.scope
        }
    }

    var frontLittle: [WindowScope] {
        (NSWindow.windowNumbers(options: []) ?? []).compactMap { number in
            controllers.first { $0.window?.windowNumber == number.intValue && $0.scope.kind == .little }?.scope
        }
    }

    var frontRegular: WindowScope? { front.first { $0.kind == .regular } }

    var key: BrowserWindowController? { controllers.first { $0.window?.isKeyWindow == true } ?? controllers.last }

    var lastProfile: ProfileID {
        front.first { $0.kind != .incognito }?.shownProfile ?? ProfileID(BrowserProfile.initialID)
    }

    func controller(_ window: WindowID) -> BrowserWindowController? { controllers.first { $0.scope.id == window } }

    @discardableResult
    func openRegular(_ request: WindowRequest = WindowRequest()) -> WindowScope? {
        if app.windows.regular.isEmpty, let saved = app.storage.closedWindows.reopenLast() {
            return open(WindowRequest(restoring: saved))
        }
        return open(request)
    }

    @discardableResult
    func reopenClosed() -> WindowScope? {
        app.storage.closedWindows.reopenLast().flatMap { open(WindowRequest(restoring: $0)) }
    }

    @discardableResult
    func open(_ request: WindowRequest) -> WindowScope? {
        let key = key
        let window = request.restoring?.id ?? WindowID(UUID())
        let opener = request.source ?? key?.scope
        let placed = WindowSpaces(app: app).place(
            window, kind: request.restoring?.kind ?? request.kind, isRestored: request.restoring != nil,
            profile: request.profile,
            preferred: request.space ?? opener.flatMap { $0.kind == .regular ? $0.selection.shownSpace : nil })
        guard let placed else { return nil }
        let scope = WindowScope(
            app: app, window: window, kind: placed.kind, space: placed.space, little: request.little)
        if let saved = request.restoring { scope.restored.restore(saved) }
        let controller = BrowserWindowController(scope: scope) { [weak self] closed in
            self?.controllers.removeAll { $0 === closed }
        }
        wire(scope)
        scope.claimed = request.claiming
        let previous = (controllers.first { $0.scope === request.source } ?? key)?.window
        let littleFrame = request.little.map { little in
            LittleBrowserFrame.first(
                for: little.session, after: controllers.last { $0.scope.little?.isPresented == true }?.window)
        }
        controllers.append(controller)
        controller.open(cascadingFrom: previous, littleFrame: littleFrame, initialAnimation: request.animation)
        scope.features.little.updateDestination()
        if request.restoring == nil {
            if let opener { scope.state.inherit(from: opener.state) }
            if !request.isEmpty { scope.features.commandBar.open(.newTab) }
        }
        return scope
    }

    private func wire(_ scope: WindowScope) {
        let others = scope.others
        others.tearOff = { [weak self, weak scope] content in
            if let scope { self?.tearOff(content, from: scope) }
        }
        others.open = { [weak self, weak scope] url in
            if let scope { self?.open(url, from: scope) }
        }
        others.openIncognito = { [weak self] url, profile in self?.openIncognito(url, profile: profile) }
        others.openLittle = { [weak self] entryPoint, profile in self?.openLittle(entryPoint, profile: profile) }
        others.regular = { [weak self] space in self?.regular(for: space) }
        scope.closing.reopenWindow = { [weak self] in self?.reopenClosed() }
        scope.closing.canReopenWindow = { [app] in !app.storage.closedWindows.records.isEmpty }
    }
}

import Foundation
import OdyIdentity

@MainActor
package final class WindowCoordinator<Engine: LiveEngine> {
    package let engine: Engine
    package internal(set) var index = ContentIndex() {
        didSet { forgetEndedWants() }
    }
    package internal(set) var windows: [WindowID] = []
    package var windowClosed: (ClosedWindowRecord) -> Void = { _ in }
    package internal(set) var isShuttingDown = false
    package internal(set) var isLeavingForQuit = false
    package let leaveChecks = SerialGate()
    var runtimes: [WindowID: WindowRuntime<Engine>] = [:]
    var creations: [ContentKey: PendingCreation] = [:]
    var failures: [ContentKey: UInt64] = [:]
    var subscriptions: [PageID: Task<Void, Never>] = [:]
    var departures: [PageID: [WindowID: Date]] = [:]
    var deferredHandoffs: [ContentKey: WindowID] = [:]
    var returns: [ContentKey: WindowID] = [:]
    package internal(set) var wantedAt: [ContentKey: Date] = [:]
    var closingGroups: [UUID: ClosingGroup] = [:]
    var closingPages: [PageID: UUID] = [:]
    var delivering: PageID?
    var leaveCheck: LeaveCheck?
    var askedForQuit: [WindowID: Set<PageID>] = [:]
    var editedForQuit: Set<PageID> = []
    var answeredForQuit: Set<PageID> = []
    var quitPrompts = QuitPrompts()
    var reopenHandles: [ContentKey: ClosedPageSessionID] = [:]
    var reclosing: [PageID: PendingReclose<Engine.Page>] = [:]
    var recovering: Set<ContentKey> = []
    var awaitingHandle: [ContentKey: UInt64] = [:]

    package init(engine: Engine) {
        self.engine = engine
    }

    package func register(_ window: WindowID, kind: WindowKind, host: any WindowHost<Engine>) {
        guard runtimes[window] == nil else { return }
        runtimes[window] = WindowRuntime(id: window, kind: kind, host: host)
        windows.append(window)
    }

    package func kind(of window: WindowID) -> WindowKind? { runtimes[window]?.kind }
    package func isClosing(_ window: WindowID) -> Bool { runtimes[window]?.isClosing ?? false }

    package func owners(of window: WindowID) -> [WindowContextController<Engine>] {
        runtimes[window].map { Array($0.owners.values) } ?? []
    }

    package func owner(of window: WindowID, in context: ContextID) -> WindowContextController<Engine>? {
        runtimes[window]?.owners[context]
    }

    @discardableResult
    package func openBrowser(for window: WindowID, in context: ContextID) -> Bool {
        guard let runtime = runtimes[window] else { return false }
        let owner = runtime.owner(in: context)
        guard owner.browser == nil else { return false }
        let browser = engine.openBrowser(
            for: window, kind: runtime.kind, in: context, claiming: runtime.host?.claim(for: context))
        owner.open(browser, events: engine.events(of: browser)) { [weak self] event in
            self?.runtimes[window]?.host?.received(event, in: context)
        }
        notify(window)
        return true
    }

    package func endOwner(of window: WindowID, in context: ContextID) {
        guard let owner = runtimes[window]?.owners[context] else { return }
        for (_, page) in owner.held { unbind(page.id)?.release() }
        for key in creations.keys where key.context == context && index.contents[key]?.holder == window {
            cancelCreation(key)
        }
        runtimes[window]?.owners[context] = nil
        owner.end()
        notify(window)
    }

    package func holder(of key: ContentKey) -> WindowID? { index.contents[key]?.holder }

    package func page(of key: ContentKey) -> Engine.Page? {
        guard let entry = index.contents[key], entry.page != nil else { return nil }
        return runtimes[entry.holder]?.owners[key.context]?.contents[key.content]
    }

    package func page(_ id: PageID) -> Engine.Page? {
        guard let binding = index.pages[id] else { return nil }
        return runtimes[binding.window]?.owners[binding.context]?.page(binding.role)
    }

    package func host(of page: PageID) -> (any WindowHost<Engine>)? {
        index.pages[page].flatMap { runtimes[$0.window]?.host }
    }

    package func isCreating(_ key: ContentKey, for window: WindowID? = nil) -> Bool {
        guard let entry = index.contents[key], entry.phase == .creating else { return false }
        return window.map { entry.holder == $0 } ?? true
    }

    @discardableResult
    package func bind(_ page: Engine.Page, as role: PageRole, in context: ContextID, to window: WindowID) -> Bool {
        guard let runtime = runtimes[window], index.pages[page.id] == nil,
            runtime.owner(in: context).page(role) == nil
        else { return false }
        if let content = role.content {
            let key = ContentKey(context: context, content: content)
            if let entry = index.contents[key] {
                guard entry.phase == .creating else { return false }
                creations[key] = nil
            }
        }
        attach(page, as: role, in: context, to: window)
        notify(window)
        return true
    }

    @discardableResult
    package func rebind(_ page: PageID, as role: PageRole) -> Bool {
        guard let binding = index.pages[page], binding.role != role,
            let owner = runtimes[binding.window]?.owners[binding.context], owner.page(role) == nil,
            role.content.map({ index.contents[ContentKey(context: binding.context, content: $0)] == nil }) ?? true,
            let held = owner.relinquish(binding.role)
        else { return false }
        index.unbind(page)
        owner.hold(held, as: role)
        index.bind(page, as: role, in: binding.context, to: binding.window)
        notify(binding.window)
        return true
    }

    @discardableResult
    package func unbind(_ page: PageID) -> Engine.Page? {
        guard let binding = index.pages[page] else { return nil }
        let held = runtimes[binding.window]?.owners[binding.context]?.relinquish(binding.role)
        if let key = index.key(of: page) {
            deferredHandoffs[key] = nil
            returns[key] = nil
        }
        index.unbind(page)
        departures[page] = nil
        resolveClose(of: page, as: .released)
        notify(binding.window)
        return held
    }

    package func release(_ page: PageID) {
        unbind(page)?.release()
    }

    func attach(_ page: Engine.Page, as role: PageRole, in context: ContextID, to window: WindowID) {
        runtimes[window]?.owner(in: context).hold(page, as: role)
        index.bind(page.id, as: role, in: context, to: window)
        if let content = role.content { reopenHandles[ContentKey(context: context, content: content)] = nil }
        subscribe(page)
    }

    func notify(_ window: WindowID) {
        runtimes[window]?.host?.runtimeChanged()
    }
}

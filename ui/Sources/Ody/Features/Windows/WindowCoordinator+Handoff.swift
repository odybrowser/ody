import Foundation
import OdyIdentity

extension WindowCoordinator {
    @discardableResult
    package func handOff(_ key: ContentKey, to receiver: WindowID, keepingFrame: Bool = true) -> Handoff {
        guard let entry = index.contents[key], entry.holder != receiver, let source = runtimes[entry.holder],
            let page = source.owners[key.context]?.contents[key.content],
            let destination = runtimes[receiver], destination.accepts(key.context)
        else { return Handoff(content: .ineligible) }
        wanted(key)
        guard entry.phase == .live, !source.isAskingToLeave, !isLeavingForQuit else {
            guard entry.phase == .live || entry.phase == .closing else { return Handoff(content: .ineligible) }
            deferredHandoffs[key] = receiver
            return Handoff(content: .deferred)
        }
        openBrowser(for: receiver, in: key.context)
        index.setPhase(.transferring, of: key)
        if keepingFrame { source.host?.willGive(page, as: .content(key.content)) }
        guard page.move(to: receiver) else {
            index.setPhase(.live, of: key)
            destination.host?.missed(page, for: key.content)
            return Handoff(content: .refused)
        }
        relocate(page, as: .content(key.content), in: key.context, from: source, to: destination)
        index.setPhase(.live, of: key)
        let peek = movePeek(anchoredAt: key, from: source, to: destination)
        notify(source.id)
        notify(receiver)
        destination.host?.took(page, as: .content(key.content), from: source.id)
        if let peek { destination.host?.took(peek, as: .peek(PeekAnchor(key.content.rawValue)), from: source.id) }
        let outstanding = outstandingPeek(anchoredAt: key, in: source)
        return Handoff(content: .moved, peek: outstanding ? .refused : peek.map { _ in .moved })
    }

    func moved(_ id: PageID, to window: WindowID) {
        guard let binding = index.pages[id], binding.window != window, let source = runtimes[binding.window],
            let destination = runtimes[window], destination.kind.isPrivate == binding.context.isPrivate,
            let page = source.owners[binding.context]?.page(binding.role),
            destination.owner(in: binding.context).page(binding.role) == nil
        else { return }
        if let key = index.key(of: id), deferredHandoffs[key] == window { deferredHandoffs[key] = nil }
        openBrowser(for: window, in: binding.context)
        relocate(page, as: binding.role, in: binding.context, from: source, to: destination)
        notify(source.id)
        notify(window)
        guard destination.host?.arrived(page, as: binding.role, from: source.id) == false,
            let key = index.key(of: id)
        else { return }
        let home = windows.first { $0 != window && runtimes[$0]?.host?.lists(key.content) == true }
        giveBack(key, to: home ?? source.id)
    }

    func giveBack(_ key: ContentKey, to window: WindowID) {
        let outcome = handOff(key, to: window, keepingFrame: false).content
        let closing = outcome == .ineligible && runtimes[window]?.isClosing == true
        returns[key] = outcome == .deferred || closing ? window : nil
        guard closing else { return }
        deferredHandoffs[key] = window
        if runtimes[window]?.isAskingToLeave == false { cancelClose(window) }
    }

    func awaitsReturn(_ window: WindowID) -> Bool { returns.values.contains(window) }

    func retrievePeek(anchoredAt key: ContentKey, for destination: WindowRuntime<Engine>) {
        let anchor = PeekAnchor(key.content.rawValue)
        guard destination.accepts(key.context),
            let source = windows.lazy.compactMap({ self.runtimes[$0] }).first(where: {
                $0.id != destination.id && $0.owners[key.context]?.peeks[anchor] != nil
            }),
            let peek = movePeek(anchoredAt: key, from: source, to: destination)
        else { return }
        notify(source.id)
        notify(destination.id)
        destination.host?.took(peek, as: .peek(anchor), from: source.id)
    }

    func resumeHandoff(of key: ContentKey) {
        guard let receiver = deferredHandoffs[key], runtimes[receiver]?.isClosing != true else { return }
        deferredHandoffs[key] = nil
        if returns[key] == receiver { return giveBack(key, to: receiver) }
        guard runtimes[receiver]?.host?.presents(key.content) == true else { return }
        handOff(key, to: receiver)
    }

    func resumeHandoffs(from window: WindowID) {
        for key in Array(deferredHandoffs.keys) where index.contents[key]?.holder == window {
            resumeHandoff(of: key)
        }
    }

    func resumeHandoffs(to window: WindowID) {
        for (key, receiver) in deferredHandoffs where receiver == window { resumeHandoff(of: key) }
    }

    func departure(of page: PageID, from window: WindowID) -> Date {
        departures[page]?[window] ?? .distantPast
    }

    private func outstandingPeek(anchoredAt key: ContentKey, in source: WindowRuntime<Engine>) -> Bool {
        source.owners[key.context]?.peeks[PeekAnchor(key.content.rawValue)] != nil
    }

    private func movePeek(
        anchoredAt key: ContentKey, from source: WindowRuntime<Engine>, to destination: WindowRuntime<Engine>
    ) -> Engine.Page? {
        let anchor = PeekAnchor(key.content.rawValue)
        guard let peek = source.owners[key.context]?.peeks[anchor],
            destination.owner(in: key.context).peeks[anchor] == nil, closingPages[peek.id] == nil,
            peek.move(to: destination.id)
        else { return nil }
        relocate(peek, as: .peek(anchor), in: key.context, from: source, to: destination)
        return peek
    }

    private func relocate(
        _ page: Engine.Page, as role: PageRole, in context: ContextID, from source: WindowRuntime<Engine>,
        to destination: WindowRuntime<Engine>
    ) {
        source.owners[context]?.relinquish(role)
        destination.owner(in: context).hold(page, as: role)
        if let content = role.content { returns[ContentKey(context: context, content: content)] = nil }
        index.move(page.id, to: destination.id)
        departures[page.id, default: [:]][source.id] = .now
    }
}

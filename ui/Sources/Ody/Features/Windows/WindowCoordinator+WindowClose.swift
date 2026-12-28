import Foundation
import OdyIdentity

extension WindowCoordinator {
    @discardableResult
    package func beginClose(_ window: WindowID) -> Bool {
        guard let runtime = runtimes[window], !runtime.isClosing else { return false }
        runtime.isClosing = true
        sendHome(from: window)
        eject(from: runtime)
        return true
    }

    package func askToLeave(_ window: WindowID) async -> Bool {
        guard runtimes[window]?.isClosing == true else { return false }
        return await leaveChecks.run {
            guard let runtime = runtimes[window], runtime.isClosing, !isShuttingDown else { return false }
            guard !awaitsReturn(window) else {
                cancelClose(window)
                return false
            }
            var (asked, leaves) = await askWhole(runtime)
            while leaves, runtimes[window]?.isClosing == true, !awaitsReturn(window),
                !pages(of: window).isSubset(of: asked)
            {
                engine.cancelLeave([window])
                (asked, leaves) = await askWhole(runtime)
            }
            guard !awaitsReturn(window) else {
                if leaves { engine.cancelLeave([window]) }
                cancelClose(window)
                return false
            }
            return leaves && runtimes[window]?.isClosing == true
        }
    }

    package func cancelClose(_ window: WindowID) {
        guard let runtime = runtimes[window], runtime.isClosing else { return }
        runtime.isClosing = false
        runtime.isAskingToLeave = false
        resumeHandoffs(from: window)
        resumeHandoffs(to: window)
        for window in windows { notify(window) }
    }

    @discardableResult
    package func finishClose(_ window: WindowID) -> ClosedWindowRecord? {
        guard let runtime = runtimes[window] else { return nil }
        if !runtime.isClosing { beginClose(window) }
        let record =
            runtime.kind == .regular
            ? runtime.host.map { ClosedWindowRecord(window: window, closedAt: .now, membership: $0.membership()) }
            : nil
        let wanted = deferredHandoffs.filter { index.contents[$0.key]?.holder == window }
        for key in creations.keys where index.contents[key]?.holder == window { cancelCreation(key) }
        for owner in runtime.owners.values {
            for (_, page) in owner.held { unbind(page.id)?.release() }
            owner.end()
        }
        runtimes[window] = nil
        windows.removeAll { $0 == window }
        leaveCheck?.closed(window)
        deferredHandoffs = deferredHandoffs.filter { $0.value != window }
        returns = returns.filter { $0.value != window }
        if runtime.kind.isPrivate { failures = failures.filter { !$0.key.context.isPrivate } }
        engine.closeWindow(window)
        for (key, receiver) in wanted where runtimes[receiver]?.host?.presents(key.content) == true {
            ensure(key, for: receiver)
        }
        if let record { windowClosed(record) }
        return record
    }

    private func askWhole(_ runtime: WindowRuntime<Engine>) async -> (asked: Set<PageID>, leaves: Bool) {
        sendHome(from: runtime.id)
        runtime.isAskingToLeave = true
        let asked = pages(of: runtime.id)
        let leaves = await ask([runtime.id])
        runtime.isAskingToLeave = false
        return (asked, leaves)
    }

    func ask(_ asked: [WindowID]) async -> Bool {
        guard !asked.isEmpty else { return true }
        let check = LeaveCheck(asked)
        leaveCheck = check
        let leaves = await check.answer { [engine] in await engine.askToLeave(asked) }
        leaveCheck = nil
        return leaves
    }

    private func eject(from runtime: WindowRuntime<Engine>) {
        guard runtime.kind.sharesPages else { return }
        let receivers = windows.compactMap { runtimes[$0] }.filter {
            $0.id != runtime.id && $0.kind.sharesPages && !$0.isClosing
        }
        guard !receivers.isEmpty else { return }
        for owner in Array(runtime.owners.values) {
            for (content, page) in owner.contents {
                let key = ContentKey(context: owner.context, content: content)
                let able = receivers.filter { $0.host?.lists(content) == true }
                let heir = able.filter { $0.host?.presents(content) == true }.max {
                    departure(of: page.id, from: $0.id) < departure(of: page.id, from: $1.id)
                }
                if let heir = heir ?? able.first { handOff(key, to: heir.id) }
            }
        }
        for key in Array(creations.keys) where index.contents[key]?.holder == runtime.id {
            if let taker = receivers.first(where: { $0.host?.presents(key.content) == true }) {
                _ = join(key, as: taker.id)
            }
        }
    }
}

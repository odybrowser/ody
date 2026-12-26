import Foundation
import OdyDomain

extension WindowCoordinator {
    @discardableResult
    package func beginClose(_ window: WindowID) -> Bool {
        guard let runtime = runtimes[window], !runtime.isClosing else { return false }
        runtime.isClosing = true
        runtime.heldAtClose = runtime.owners.values.flatMap { owner in
            owner.contents.keys.map { ContentKey(context: owner.context, content: $0) }
        }
        eject(from: runtime)
        return true
    }

    package func askToLeave(_ window: WindowID) async -> Bool {
        guard runtimes[window]?.isClosing == true else { return false }
        return await leaveChecks.run {
            guard let runtime = runtimes[window], runtime.isClosing, !isShuttingDown else { return false }
            runtime.isAskingToLeave = true
            let leaves = await ask([window])
            runtime.isAskingToLeave = false
            return leaves && runtimes[window]?.isClosing == true
        }
    }

    package func cancelClose(_ window: WindowID) {
        guard let runtime = runtimes[window], runtime.isClosing else { return }
        runtime.isClosing = false
        runtime.isAskingToLeave = false
        resumeHandoffs(from: window)
        for window in windows { notify(window) }
    }

    @discardableResult
    package func finishClose(_ window: WindowID) -> ClosedWindowRecord? {
        guard let runtime = runtimes[window] else { return nil }
        if !runtime.isClosing { beginClose(window) }
        let record =
            runtime.kind == .regular
            ? runtime.host.map {
                ClosedWindowRecord(
                    window: window, closedAt: .now, membership: $0.membership(), contents: runtime.heldAtClose)
            } : nil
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
        if runtime.kind.isPrivate { failures = failures.filter { !$0.key.context.isPrivate } }
        engine.closeWindow(window)
        if let record {
            closedWindows.append(record)
            if closedWindows.count > ClosedWindowRecord.limit { closedWindows.removeFirst() }
        }
        for (key, receiver) in wanted where runtimes[receiver]?.host?.presents(key.content) == true {
            ensure(key, for: receiver)
        }
        return record
    }

    package func askToLeaveForQuit() async -> Bool {
        await leaveChecks.run {
            let asked = windows
            for window in asked { runtimes[window]?.isAskingToLeave = true }
            let leaves = await ask(asked)
            for window in asked { runtimes[window]?.isAskingToLeave = false }
            if !leaves { for window in asked { resumeHandoffs(from: window) } }
            return leaves
        }
    }

    package func cancelLeaveForQuit() {
        engine.cancelLeave(windows)
    }

    package func beginShutdown() {
        isShuttingDown = true
    }

    private func ask(_ asked: [WindowID]) async -> Bool {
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
                let showing = receivers.filter { $0.host?.presents(content) == true }
                let heir = showing.max {
                    departure(of: page.id, from: $0.id) < departure(of: page.id, from: $1.id)
                }
                if let heir = heir ?? receivers.first { handOff(key, to: heir.id) }
            }
        }
        for key in Array(creations.keys) where index.contents[key]?.holder == runtime.id {
            if let taker = receivers.first(where: { $0.host?.presents(key.content) == true }) {
                _ = join(key, as: taker.id)
            }
        }
    }
}

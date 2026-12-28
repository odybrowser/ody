import OdyIdentity

extension WindowCoordinator {
    package var leaveCoversEveryPage: Bool { windows.allSatisfy(isCovered) }

    package func askToLeaveForQuit() async -> Bool {
        await leaveChecks.run {
            for window in windows { sendHome(from: window) }
            isLeavingForQuit = true
            repeat {
                guard await askStaleForQuit() else { return false }
            } while !leaveCoversEveryPage
            return true
        }
    }

    private func askStaleForQuit() async -> Bool {
        let stale = windows.filter { askedForQuit[$0] != nil && !isCovered($0) }
        if !stale.isEmpty { engine.cancelLeave(stale) }
        for window in stale {
            answeredForQuit.formUnion(
                askedForQuit[window, default: []].intersection(quitPrompts.accepted).subtracting(editedForQuit))
            askedForQuit[window] = nil
        }
        for window in windows where askedForQuit[window] == nil && runtimes[window] != nil {
            let asked = pages(of: window)
            askedForQuit[window] = asked
            editedForQuit.subtract(asked)
            quitPrompts.began(window)
            let leaves = await ask([window])
            answeredForQuit.subtract(asked)
            if leaves {
                quitPrompts.approved(asked)
                continue
            }
            askedForQuit[window] = nil
            let approved = windows.filter { askedForQuit[$0] != nil }
            if !approved.isEmpty { engine.cancelLeave(approved) }
            stayAfterQuit()
            return false
        }
        return true
    }

    package func cancelLeaveForQuit() {
        engine.cancelLeave(windows)
        stayAfterQuit()
    }

    package func beginShutdown() {
        isShuttingDown = true
    }

    package func hasAnsweredForQuit(_ page: PageID) -> Bool { answeredForQuit.contains(page) }

    package func leavePromptShown(on page: PageID) {
        if isLeavingForQuit { quitPrompts.shown(on: page) }
    }

    package func waitedForQuit() {
        if isLeavingForQuit { quitPrompts.waited() }
    }

    func noteInputForQuit(on page: PageID) {
        quitPrompts.touched(page)
        guard let window = index.pages[page]?.window else { return }
        if askedForQuit[window]?.contains(page) == true {
            editedForQuit.insert(page)
        } else {
            answeredForQuit.remove(page)
        }
    }

    private func stayAfterQuit() {
        isLeavingForQuit = false
        askedForQuit = [:]
        editedForQuit = []
        answeredForQuit = []
        quitPrompts = QuitPrompts()
        for window in windows { resumeHandoffs(from: window) }
    }

    private func isCovered(_ window: WindowID) -> Bool {
        let open = pages(of: window)
        return open.isSubset(of: askedForQuit[window] ?? []) && open.isDisjoint(with: editedForQuit)
            && (askedForQuit[window] == nil || quitPrompts.isFresh(window))
    }

    func pages(of window: WindowID) -> Set<PageID> {
        Set(index.pages.filter { $0.value.window == window }.keys)
    }
}

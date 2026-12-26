import OdyDomain

extension WindowCoordinator {
    package var leaveCoversEveryPage: Bool { windows.allSatisfy(isCovered) }

    package func askToLeaveForQuit() async -> Bool {
        await leaveChecks.run {
            isLeavingForQuit = true
            let stale = windows.filter { askedForQuit[$0] != nil && !isCovered($0) }
            if !stale.isEmpty { engine.cancelLeave(stale) }
            for window in stale { askedForQuit[window] = nil }
            for window in windows where askedForQuit[window] == nil && runtimes[window] != nil {
                askedForQuit[window] = pages(of: window)
                if await ask([window]) { continue }
                askedForQuit[window] = nil
                let approved = windows.filter { askedForQuit[$0] != nil }
                if !approved.isEmpty { engine.cancelLeave(approved) }
                stayAfterQuit()
                return false
            }
            return true
        }
    }

    package func cancelLeaveForQuit() {
        engine.cancelLeave(windows)
        stayAfterQuit()
    }

    package func beginShutdown() {
        isShuttingDown = true
    }

    private func stayAfterQuit() {
        isLeavingForQuit = false
        askedForQuit = [:]
        for window in windows { resumeHandoffs(from: window) }
    }

    private func isCovered(_ window: WindowID) -> Bool {
        pages(of: window).isSubset(of: askedForQuit[window] ?? [])
    }

    private func pages(of window: WindowID) -> Set<PageID> {
        Set(index.pages.filter { $0.value.window == window }.keys)
    }
}

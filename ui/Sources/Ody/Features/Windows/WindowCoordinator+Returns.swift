import OdyIdentity

extension WindowCoordinator {
    package func isAway(_ page: PageID) -> Bool {
        index.key(of: page).flatMap(home(of:)) != nil
    }

    package func mayCloseUnasked(_ window: WindowID) -> Bool {
        guard !isShuttingDown else { return true }
        sendHome(from: window)
        let holdsAway = index.contents.contains { $0.value.holder == window && home(of: $0.key) != nil }
        return !holdsAway && !awaitsReturn(window)
    }

    func home(of key: ContentKey) -> WindowID? {
        guard let entry = index.contents[key], entry.page != nil,
            runtimes[entry.holder]?.host?.lists(key.content) == false
        else { return nil }
        let listers = windows.filter { $0 != entry.holder && runtimes[$0]?.host?.lists(key.content) == true }
        return listers.first { runtimes[$0]?.isClosing == false } ?? listers.first
    }

    func giveBack(_ key: ContentKey, to window: WindowID) {
        let outcome = handOff(key, to: window, keepingFrame: false).content
        if outcome == .ineligible, runtimes[window]?.isClosing == true {
            deferredHandoffs[key] = window
            if runtimes[window]?.isAskingToLeave == false { cancelClose(window) }
        }
        if let page = page(of: key), isAway(page.id) { host(of: page.id)?.stranded(page) }
    }

    func sendHome(_ key: ContentKey) {
        if let home = home(of: key) { giveBack(key, to: home) }
    }

    func sendHome(from window: WindowID) {
        for (key, entry) in index.contents where entry.holder == window { sendHome(key) }
    }

    func awaitsReturn(_ window: WindowID) -> Bool {
        index.contents.keys.contains { home(of: $0) == window }
    }
}

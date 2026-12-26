import Foundation

@MainActor
enum StubRestores {
    private struct Opened {
        weak var browser: StubBrowser?
    }

    static var holdsNew = ProcessInfo.processInfo.environment["ODY_STUB_RESTORE"] == "hold"
    private static var opened: [Opened] = []
    private(set) static var held = 0
    private(set) static var delivered = 0

    static func holds(_ browser: StubBrowser) -> Bool {
        opened.removeAll { $0.browser == nil }
        opened.append(Opened(browser: browser))
        if holdsNew { held += 1 }
        return holdsNew
    }

    static func deliver(window: UUID, profile: UUID, sessions: [Int32]) -> Bool {
        let browser = opened.compactMap(\.browser).first {
            $0.browserWindowID == window && $0.profileID == profile && !$0.isIncognito
        }
        guard let browser else { return false }
        browser.restore(sessions)
        delivered += 1
        return true
    }
}

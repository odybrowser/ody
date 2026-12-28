import OdyIdentity

struct QuitPrompts {
    private var waits = 0
    private var askedAt: [WindowID: Int] = [:]
    private var prompting: Set<PageID> = []
    private(set) var accepted: Set<PageID> = []

    mutating func began(_ window: WindowID) {
        askedAt[window] = waits
    }

    mutating func shown(on page: PageID) {
        waits += 1
        prompting.insert(page)
    }

    mutating func waited() {
        waits += 1
    }

    mutating func approved(_ pages: Set<PageID>) {
        accepted.formUnion(prompting.intersection(pages))
        prompting.subtract(pages)
    }

    mutating func touched(_ page: PageID) {
        accepted.remove(page)
    }

    func isFresh(_ window: WindowID) -> Bool { askedAt[window] == waits }
}

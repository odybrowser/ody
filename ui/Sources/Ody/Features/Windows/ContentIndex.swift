import OdyDomain

package struct ContentIndex: Sendable {
    package struct Entry: Equatable, Sendable, Codable {
        package var holder: WindowID
        package var generation: UInt64
        package var phase: ContentPhase
        package var page: PageID?
    }

    package struct Binding: Equatable, Sendable, Codable {
        package var window: WindowID
        package var context: ContextID
        package var role: PageRole
    }

    package private(set) var contents: [ContentKey: Entry] = [:]
    package private(set) var pages: [PageID: Binding] = [:]
    private var contexts: [ContentID: [ContextID]] = [:]
    private var lastGeneration: UInt64 = 0

    package init() {}

    package func key(of page: PageID) -> ContentKey? {
        guard let binding = pages[page], let content = binding.role.content else { return nil }
        return ContentKey(context: binding.context, content: content)
    }

    package func key(of content: ContentID) -> ContentKey? {
        contexts[content]?.first.map { ContentKey(context: $0, content: content) }
    }

    mutating func reserve(_ key: ContentKey, for window: WindowID) -> UInt64 {
        lastGeneration += 1
        set(Entry(holder: window, generation: lastGeneration, phase: .creating, page: nil), for: key)
        return lastGeneration
    }

    mutating func bind(_ page: PageID, as role: PageRole, in context: ContextID, to window: WindowID) {
        pages[page] = Binding(window: window, context: context, role: role)
        guard let content = role.content else { return }
        let key = ContentKey(context: context, content: content)
        if contents[key] == nil { lastGeneration += 1 }
        let generation = contents[key]?.generation ?? lastGeneration
        set(Entry(holder: window, generation: generation, phase: .live, page: page), for: key)
    }

    mutating func unbind(_ page: PageID) {
        guard let key = key(of: page) else {
            pages[page] = nil
            return
        }
        pages[page] = nil
        if contents[key]?.page == page { set(nil, for: key) }
    }

    mutating func clear(_ key: ContentKey, generation: UInt64) {
        if contents[key]?.generation == generation, contents[key]?.page == nil { set(nil, for: key) }
    }

    mutating func move(_ page: PageID, to window: WindowID) {
        pages[page]?.window = window
        if let key = key(of: page) { contents[key]?.holder = window }
    }

    mutating func setHolder(_ window: WindowID, of key: ContentKey) {
        contents[key]?.holder = window
    }

    mutating func setPhase(_ phase: ContentPhase, of key: ContentKey) {
        contents[key]?.phase = phase
    }

    private mutating func set(_ entry: Entry?, for key: ContentKey) {
        let known = contents[key] != nil
        contents[key] = entry
        if entry != nil, !known {
            contexts[key.content, default: []].append(key.context)
        } else if entry == nil, known {
            contexts[key.content]?.removeAll { $0 == key.context }
            if contexts[key.content]?.isEmpty == true { contexts[key.content] = nil }
        }
    }
}

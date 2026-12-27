import OdyIdentity

@MainActor
package final class WindowContextController<Engine: LiveEngine> {
    package let window: WindowID
    package let context: ContextID
    package private(set) var browser: Engine.Browser?
    package private(set) var contents: [ContentID: Engine.Page] = [:]
    package private(set) var peeks: [PeekAnchor: Engine.Page] = [:]
    private var browserEvents: Task<Void, Never>?

    init(window: WindowID, context: ContextID) {
        self.window = window
        self.context = context
    }

    package func page(_ role: PageRole) -> Engine.Page? {
        switch role {
        case .content(let content): contents[content]
        case .peek(let anchor): peeks[anchor]
        }
    }

    package var held: [(role: PageRole, page: Engine.Page)] {
        contents.map { (.content($0.key), $0.value) } + peeks.map { (.peek($0.key), $0.value) }
    }

    func open(
        _ browser: Engine.Browser, events: AsyncStream<Engine.BrowserEvent>,
        deliver: @escaping @MainActor (Engine.BrowserEvent) -> Void
    ) {
        self.browser = browser
        browserEvents?.cancel()
        browserEvents = Task { for await event in events { deliver(event) } }
    }

    func hold(_ page: Engine.Page, as role: PageRole) {
        switch role {
        case .content(let content): contents[content] = page
        case .peek(let anchor): peeks[anchor] = page
        }
    }

    @discardableResult
    func relinquish(_ role: PageRole) -> Engine.Page? {
        switch role {
        case .content(let content): contents.removeValue(forKey: content)
        case .peek(let anchor): peeks.removeValue(forKey: anchor)
        }
    }

    func end() {
        browserEvents?.cancel()
        browserEvents = nil
        browser = nil
    }
}

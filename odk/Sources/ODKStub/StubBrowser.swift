import AppKit
import ODK
import Observation
import SwiftUI

@MainActor
@Observable
final class StubBrowser: Browser {
    var extensionActions: [ExtensionAction] {
        extensions.items.filter(\.isEnabled).map { item in
            ExtensionAction(
                id: item.id, name: item.name, tooltip: item.name, icon: StubExtensions.icon(for: item.id),
                pinnedPosition: extensions.pinned.firstIndex(of: item.id))
        }
    }
    private(set) var extensionPopup: ExtensionPopup?
    let events: AsyncStream<BrowserEvent>
    @ObservationIgnored private let continuation: AsyncStream<BrowserEvent>.Continuation
    @ObservationIgnored private let context: StubBrowserContext
    @ObservationIgnored private let windowID: UUID
    private var extensions: StubExtensions { context.stubExtensions }

    init(windowID: UUID, context: StubBrowserContext, pages: [StubPage] = []) {
        self.windowID = windowID
        self.context = context
        (events, continuation) = AsyncStream<BrowserEvent>.makeStream()
        if !StubRestores.holds(self) { continuation.yield(.restoredPages([])) }
        for page in pages { continuation.yield(.opened(page, isActive: true)) }
    }

    func runExtensionAction(_ id: ExtensionAction.ID) {
        guard let item = extensions.items.first(where: { $0.id == id }) else { return }
        let popup = ExtensionPopup(extensionID: id, view: NSView(), size: CGSize(width: 320, height: 200))
        let content = StubPopupView(
            name: item.name,
            grow: { [weak popup] in popup?.size.height += 80 },
            openTab: { [weak self] in self?.openTab("/popup-link", of: id) },
            close: { [weak self] in self?.closeExtensionPopup() })
        let hosted = NSHostingView(rootView: content)
        hosted.autoresizingMask = [.width, .height]
        popup.view.addSubview(hosted)
        extensionPopup = popup
    }

    func setExtensionPinned(_ pinned: Bool, id: ExtensionAction.ID) { extensions.setPinned(pinned, id: id) }

    func showExtensionMenu(for id: ExtensionAction.ID) {
        guard let item = extensions.items.first(where: { $0.id == id }) else { return }
        let isPinned = extensions.pinned.contains(id)
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(StubMenuItem(item.name, enabled: false) {})
        menu.addItem(.separator())
        menu.addItem(
            StubMenuItem("Remove from Ody") { [weak self] in
                guard let self else { return }
                StubPage.active(in: windowID)?.askToRemove(item)
            })
        menu.addItem(
            StubMenuItem(isPinned ? "Unpin" : "Pin") { [weak self] in self?.extensions.setPinned(!isPinned, id: id) })
        menu.addItem(.separator())
        menu.addItem(StubMenuItem("Manage Extension") { [weak self] in self?.openTab("/manage", of: id) })
        menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    }

    func closeExtensionPopup() { extensionPopup = nil }

    var profileID: UUID { context.id }
    var isIncognito: Bool { context.isIncognito }
    var browserWindowID: UUID { windowID }

    func restore(_ sessions: [Int32]) {
        var restored: [RestoredPage] = []
        for session in sessions {
            let page = StubPage(id: UUID(), windowID: windowID, context: context)
            if let url = URL(string: "https://restored.stub/\(session)") { page.load(url) }
            restored.append(RestoredPage(lastSessionID: session, page: page))
        }
        continuation.yield(.restoredPages(restored))
    }

    private func openTab(_ path: String, of id: String) {
        guard let url = URL(string: "https://\(id).stub\(path)") else { return }
        let page = StubPage(id: UUID(), windowID: windowID, context: context)
        page.load(url)
        continuation.yield(.opened(page, isActive: true))
    }
}

private struct StubPopupView: View {
    let name: String
    let grow: () -> Void
    let openTab: () -> Void
    let close: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Text(name).font(.system(size: 15, weight: .semibold))
            Text("Stub popup").font(.system(size: 11)).foregroundStyle(.tertiary)
            Button("Grow", action: grow)
            Button("Open a tab", action: openTab)
            Button("Close itself", action: close)
        }
        .buttonStyle(.link)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .textBackgroundColor))
    }
}

import AppKit
import SwiftUI

extension View {
    func spaceContextMenu(isEnabled: Bool = true, _ menu: @escaping () -> SpaceMenu) -> some View {
        background(PlatformContextMenu(isEnabled: isEnabled, isSpaceMenu: true) { menu().make() })
    }

    func platformContextMenu(isEnabled: Bool = true, _ menu: @escaping () -> NSMenu) -> some View {
        background(PlatformContextMenu(isEnabled: isEnabled, isSpaceMenu: false, menu: menu))
            .sidebarMenuExclusion()
    }

    func sidebarMenuExclusion(includingItemMenus: Bool = false) -> some View {
        background(SpaceMenuExclusion(includingItemMenus: includingItemMenus))
    }
}

private struct PlatformContextMenu: NSViewRepresentable {
    let isEnabled: Bool
    let isSpaceMenu: Bool
    let menu: () -> NSMenu

    func makeNSView(context: Context) -> PlatformContextMenuView { PlatformContextMenuView() }

    func updateNSView(_ view: PlatformContextMenuView, context: Context) {
        view.menuBuilder = isEnabled ? menu : nil
        view.isSpaceMenu = isSpaceMenu
    }

    static func dismantleNSView(_ view: PlatformContextMenuView, coordinator: ()) { view.stopMonitoring() }
}

private final class PlatformContextMenuView: NSView {
    var menuBuilder: (() -> NSMenu)?
    var isSpaceMenu = false
    private var monitor: Any?

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        stopMonitoring()
        guard window != nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.rightMouseDown, .leftMouseDown]) { [weak self] event in
            MainActor.assumeIsolated { self?.open(for: event) == true } ? nil : event
        }
    }

    func stopMonitoring() {
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
    }

    private func open(for event: NSEvent) -> Bool {
        guard event.window === window, !isHiddenOrHasHiddenAncestor,
            event.type == .rightMouseDown || event.modifierFlags.contains(.control),
            contains(convert(event.locationInWindow, from: nil)),
            !SpaceMenuExclusionView.excludes(event, isSpaceMenu: isSpaceMenu), let menuBuilder
        else { return false }
        let built = menuBuilder()
        built.appearance = window?.effectiveAppearance
        NSMenu.popUpContextMenu(built, with: event, for: self)
        return true
    }
}

private struct SpaceMenuExclusion: NSViewRepresentable {
    let includingItemMenus: Bool

    func makeNSView(context: Context) -> SpaceMenuExclusionView { SpaceMenuExclusionView() }

    func updateNSView(_ view: SpaceMenuExclusionView, context: Context) { view.includingItemMenus = includingItemMenus }
}

private extension NSView {
    func contains(_ point: NSPoint) -> Bool { bounds.contains(point) && visibleRect.contains(point) }
}

private final class SpaceMenuExclusionView: NSView {
    var includingItemMenus = false
    private static let all = NSHashTable<SpaceMenuExclusionView>.weakObjects()

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil { Self.all.remove(self) } else { Self.all.add(self) }
    }

    static func excludes(_ event: NSEvent, isSpaceMenu: Bool) -> Bool {
        all.allObjects.contains { view in
            (isSpaceMenu || view.includingItemMenus) && view.window === event.window
                && !view.isHiddenOrHasHiddenAncestor
                && view.contains(view.convert(event.locationInWindow, from: nil))
        }
    }
}

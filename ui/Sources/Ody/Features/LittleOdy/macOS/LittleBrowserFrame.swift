import AppKit
import OdyApplication

enum LittleBrowserFrame {
    static let barSize = LittleFrames.barSize
    static let minSize = LittleFrames.minSize
    static let savedRectKey = "ModalWindowController_rect"

    static var savedSize: NSSize {
        LittleFrames.pageSize(
            saved: UserDefaults.standard.string(forKey: savedRectKey).map { NSRectFromString($0).size })
    }

    static func save(_ frame: NSRect) {
        UserDefaults.standard.set(NSStringFromRect(frame), forKey: savedRectKey)
    }

    @MainActor static func first(for session: LittleBrowserSession, after newest: NSWindow?) -> NSRect {
        switch session.preferredFrame.anchor {
        case .topRight(let corner):
            return LittleFrames.bar(under: corner, visible: visibleFrame(of: screen(at: corner)))
        case .center(let point):
            guard let newest else {
                return LittleFrames.centered(savedSize, on: point, visible: visibleFrame(of: screen(at: point)))
            }
            return LittleFrames.cascaded(from: newest.frame, visible: visibleFrame(of: newest.screen))
        }
    }

    static func page(growingFrom bar: NSRect, on screen: NSScreen?) -> NSRect {
        LittleFrames.centered(savedSize, on: NSPoint(x: bar.midX, y: bar.midY), visible: visibleFrame(of: screen))
    }

    static func screen(at point: NSPoint) -> NSScreen? {
        NSScreen.screens.first { NSMouseInRect(point, $0.frame, false) }
    }

    private static func visibleFrame(of screen: NSScreen?) -> NSRect? { (screen ?? NSScreen.main)?.visibleFrame }
}

extension LittleBrowserSession {
    @MainActor init(entryPoint: LittleBrowserEntryPoint) {
        let pointer = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(pointer) } ?? NSScreen.main
        self.init(entryPoint: entryPoint, pointer: pointer, visibleFrame: screen?.visibleFrame ?? .zero)
    }

    var screen: NSScreen? { LittleBrowserFrame.screen(at: preferredFrame.point) }
}

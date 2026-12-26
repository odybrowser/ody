import AppKit
import SwiftUI

@MainActor
final class PictureInPictureWindow {
    private static let positionKey = "LastPiPPosition"
    private static let initialWidth: CGFloat = 320
    private static let minimumSize = NSSize(width: 224, height: 126)

    var videoSize = CGSize(width: 16, height: 9) {
        didSet { if videoSize != oldValue, panel.isVisible { motion.place(at: fittedFrame(at: motion.position)) } }
    }

    private let panel: NSPanel
    private let motion: MovableWindowMotion
    private let content: PictureInPictureContentView
    private var videoView: NSView?

    init(onBackToTab: @escaping () -> Void, onMinimize: @escaping () -> Void, onClose: @escaping () -> Void) {
        panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: Self.minimumSize), styleMask: [.nonactivatingPanel, .resizable],
            backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.managed, .fullScreenAuxiliary, .canJoinAllSpaces]
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.canHide = false
        panel.acceptsMouseMovedEvents = true
        motion = MovableWindowMotion(window: panel)
        content = PictureInPictureContentView(
            motion: motion, onBackToTab: onBackToTab, onMinimize: onMinimize, onClose: onClose)
        panel.contentView = content
    }

    func show(_ view: NSView, videoSize: CGSize?, player: ObservablePlayer, closeEnabled: Bool) {
        content.show(player, closeEnabled: closeEnabled)
        if videoView !== view {
            videoView?.removeFromSuperview()
            videoView = view
            content.host(view)
        }
        if let videoSize, videoSize.width > 0, videoSize.height > 0 { self.videoSize = videoSize }
        guard !panel.isVisible else { return }
        let position = savedPosition ?? .screen(.bottomRight, nil, nil)
        motion.open(at: position, frame: fittedFrame(at: position))
    }

    func dismiss() {
        guard panel.isVisible else { return }
        if let data = try? JSONEncoder().encode(motion.position) {
            UserDefaults.standard.set(String(decoding: data, as: UTF8.self), forKey: Self.positionKey)
        }
        motion.stop()
        content.dismiss()
        panel.orderOut(nil)
        videoView?.removeFromSuperview()
        videoView = nil
    }

    private var savedPosition: WindowPosition? {
        UserDefaults.standard.string(forKey: Self.positionKey)
            .flatMap { try? JSONDecoder().decode(WindowPosition.self, from: Data($0.utf8)) }
    }

    private func fittedFrame(at position: WindowPosition) -> NSRect {
        let ratio = videoSize.height / videoSize.width
        let minimumWidth = max(Self.minimumSize.width, Self.minimumSize.height / ratio)
        panel.contentAspectRatio = videoSize
        panel.contentMinSize = NSSize(width: minimumWidth, height: minimumWidth * ratio)
        func size(_ width: CGFloat, on screen: NSScreen) -> NSSize {
            panel.contentMaxSize = screen.largestMovableWindow(like: videoSize)
            let width = max(min(width, panel.contentMaxSize.width), minimumWidth)
            return NSSize(width: width, height: width * ratio)
        }
        switch position {
        case .screen(let corner, let saved, let index):
            let screens = NSScreen.screens
            guard let screen = index.flatMap({ screens.indices.contains($0) ? screens[$0] : nil }) ?? .main
            else { return .zero }
            return screen.frame(at: corner, size: size(saved?.width ?? Self.initialWidth, on: screen))
        case .absolute(let saved):
            guard let screen = NSScreen.holding(saved) else { return saved }
            let size = size(saved.width, on: screen)
            return NSRect(origin: NSPoint(x: saved.minX, y: saved.maxY - size.height), size: size)
                .moved(inside: screen.movableWindowBounds)
        }
    }
}

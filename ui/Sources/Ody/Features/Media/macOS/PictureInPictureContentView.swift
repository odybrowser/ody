import AppKit
import SwiftUI

final class PictureInPictureContentView: NSView {
    private let backToTab = PictureInPictureContentView.button(
        symbol: "arrow.up.left", label: "Back to Tab")
    private let minimize = PictureInPictureContentView.button(symbol: "minus", label: "Minimize")
    private let close = PictureInPictureContentView.button(symbol: "xmark", label: "Close")
    private let arrow: GrowingGlyphView
    private var hoveredButton: NSButton? {
        didSet {
            guard hoveredButton !== oldValue else { return }
            for button in [backToTab, minimize, close] {
                guard let layer = button.layer else { continue }
                let fill = NSColor.white.withAlphaComponent(button === hoveredButton ? 0.3 : 0.2).cgColor
                let animation = CABasicAnimation(keyPath: "backgroundColor")
                animation.fromValue = layer.presentation()?.backgroundColor ?? layer.backgroundColor
                animation.duration = 0.15
                layer.backgroundColor = fill
                layer.add(animation, forKey: "fill")
            }
            arrow.isGrown = hoveredButton === backToTab
        }
    }
    private var toolTipController: OdyToolTipController?
    private let toolTipIDs = [UUID(), UUID()]
    private let scrim = NSView()
    private var playback: PlaybackHostingView?
    private var player: ObservablePlayer?
    private var closeEnabled = true
    private let motion: MovableWindowMotion
    private var isHovered = false
    private var showsControls = false
    private let onBackToTab: () -> Void
    private let onMinimize: () -> Void
    private let onClose: () -> Void
    private var hidesControls: Task<Void, Never>?

    init(
        motion: MovableWindowMotion, onBackToTab: @escaping () -> Void, onMinimize: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.motion = motion
        self.onBackToTab = onBackToTab
        self.onMinimize = onMinimize
        self.onClose = onClose
        let image = backToTab.image ?? NSImage()
        arrow = GrowingGlyphView(image: image)
        backToTab.image = NSImage(size: image.size)
        backToTab.addSubview(arrow)
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 6
        layer?.masksToBounds = true
        layer?.backgroundColor = NSColor.black.cgColor
        backToTab.setAccessibilityHelp("Back to Tab")
        backToTab.target = self
        backToTab.action = #selector(pressBackToTab)
        minimize.setAccessibilityHelp("Minimize")
        minimize.target = self
        minimize.action = #selector(pressMinimize)
        close.target = self
        close.action = #selector(pressClose)
        scrim.wantsLayer = true
        scrim.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.33).cgColor
        for control in [scrim, backToTab, minimize, close] {
            control.isHidden = true
            control.alphaValue = 0
            addSubview(control)
        }
        addTrackingArea(
            NSTrackingArea(
                rect: .zero,
                options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect, .enabledDuringMouseDrag],
                owner: self))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func host(_ view: NSView) {
        view.frame = bounds
        view.autoresizingMask = [.width, .height]
        addSubview(view, positioned: .below, relativeTo: scrim)
    }

    func show(_ player: ObservablePlayer, closeEnabled: Bool) {
        guard player !== self.player else { return }
        dismiss()
        self.player = player
        self.closeEnabled = closeEnabled
        let playback = PlaybackHostingView(
            rootView: PlaybackControls(player: player) { [weak self] in self?.revealControls() })
        playback.sizingOptions = []
        playback.frame = bounds
        playback.autoresizingMask = [.width, .height]
        playback.isHidden = true
        playback.alphaValue = 0
        addSubview(playback, positioned: .above, relativeTo: scrim)
        self.playback = playback
        needsLayout = true
        observeScrubbing(of: player)
    }

    func dismiss() {
        dismissToolTip()
        hidesControls?.cancel()
        showsControls = false
        player?.invalidate()
        player = nil
        playback?.removeFromSuperview()
        playback = nil
        updateControls(animated: false)
    }

    private func observeScrubbing(of player: ObservablePlayer) {
        withObservationTracking {
            _ = player.scrubSpeed
        } onChange: { [weak self, weak player] in
            Task { @MainActor in
                guard let self, let player, player === self.player else { return }
                self.updateControls(animated: true)
                self.observeScrubbing(of: player)
            }
        }
    }

    override func layout() {
        super.layout()
        scrim.frame = bounds
        let inset: CGFloat = bounds.width < 280 ? 12 : 16
        backToTab.title = bounds.width < 400 ? "" : "Back to Tab"
        minimize.title = bounds.width < 280 ? "" : "Minimize"
        close.title = bounds.width < 280 ? "" : "Close"
        for button in [backToTab, minimize, close] {
            button.imagePosition = button.title.isEmpty ? .imageOnly : .imageLeading
        }
        let backWidth: CGFloat = bounds.width < 400 ? 28 : 109
        let minimizeWidth: CGFloat = bounds.width < 280 ? 29 : 91
        let closeWidth: CGFloat = bounds.width < 280 ? 29 : 72
        let y = bounds.maxY - inset - 28
        backToTab.frame = NSRect(x: inset, y: y, width: backWidth, height: 28)
        close.frame = NSRect(x: bounds.maxX - inset - closeWidth, y: y, width: closeWidth, height: 28)
        let minimizeMaxX = closeEnabled ? close.frame.minX - 8 : bounds.maxX - inset
        minimize.frame = NSRect(x: minimizeMaxX - minimizeWidth, y: y, width: minimizeWidth, height: 28)
        arrow.frame = backToTab.cell?.imageRect(forBounds: backToTab.bounds) ?? .zero
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let hit = super.hitTest(point) else { return nil }
        if hit is NSButton { return hit }
        if let playback, hit.isDescendant(of: playback) { return hit }
        return self
    }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 { onBackToTab() }
    }
    override func mouseDragged(with event: NSEvent) { motion.dragMoved() }
    override func mouseUp(with event: NSEvent) { motion.dragEnded() }
    override func viewWillStartLiveResize() {
        super.viewWillStartLiveResize()
        motion.stop()
    }
    override func viewDidEndLiveResize() {
        super.viewDidEndLiveResize()
        motion.settle()
    }
    override func mouseEntered(with event: NSEvent) {
        isHovered = true
        revealControls()
        updateHover(event)
    }
    override func mouseExited(with event: NSEvent) {
        isHovered = false
        hidesControls?.cancel()
        hideControls()
    }
    override func mouseMoved(with event: NSEvent) {
        isHovered = true
        if hypot(event.deltaX, event.deltaY) >= 3 { revealControls() }
        updateHover(event)
    }

    private func updateHover(_ event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        hoveredButton = [backToTab, minimize, close].first { !$0.isHidden && $0.frame.contains(point) }
        let buttons = [(backToTab, "Back to Tab"), (minimize, "Minimize")]
        guard let window, let index = buttons.firstIndex(where: { $0.0 === hoveredButton })
        else { return dismissToolTip() }
        let host = OdyToolTipController.host(for: window)
        toolTipController = host
        host.unregister(toolTipIDs[1 - index])
        host.register(
            toolTipIDs[index], configuration: .init(title: buttons[index].1),
            palette: .pictureInPicture(window.effectiveAppearance))
    }

    func dismissToolTip() {
        toolTipIDs.forEach { toolTipController?.unregister($0) }
        toolTipController = nil
    }

    private func revealControls() {
        guard isHovered else { return }
        hidesControls?.cancel()
        showsControls = true
        updateControls(animated: true)
        hidesControls = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { self?.hideControls() }
        }
    }

    private func hideControls() {
        dismissToolTip()
        hoveredButton = nil
        showsControls = false
        updateControls(animated: true)
    }

    private func updateControls(animated: Bool) {
        let isScrubbing = player?.scrubSpeed != nil
        var alphas: [(NSView, CGFloat)] = [(scrim, showsControls ? 1 : 0)]
        if let playback { alphas.append((playback, showsControls ? 1 : 0)) }
        for button in [backToTab, minimize, close] {
            alphas.append((button, showsControls && !isScrubbing && (closeEnabled || button !== close) ? 1 : 0))
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = animated ? 0.3 : 0
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.25, 0.1, 0.25, 1)
            for (view, alpha) in alphas {
                if alpha > 0 { view.isHidden = false }
                view.animator().alphaValue = alpha
            }
        } completionHandler: {
            MainActor.assumeIsolated { alphas.forEach { $0.0.isHidden = $0.0.alphaValue == 0 } }
        }
    }

    @objc private func pressBackToTab() { onBackToTab() }
    @objc private func pressMinimize() { onMinimize() }
    @objc private func pressClose() { onClose() }

    private static func button(symbol: String, label: String) -> NSButton {
        let configuration = NSImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(configuration)
        let button = NSButton(title: "", image: image ?? NSImage(), target: nil, action: nil)
        button.isBordered = false
        button.imagePosition = .imageLeading
        button.imageHugsTitle = true
        button.font = .systemFont(ofSize: 13, weight: .semibold)
        button.contentTintColor = .white
        button.setAccessibilityLabel(label)
        button.wantsLayer = true
        button.layer?.cornerRadius = 8
        button.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.2).cgColor
        return button
    }
}

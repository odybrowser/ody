import AppKit
import SwiftUI

final class PlaybackHostingView: NSHostingView<PlaybackControls> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class GrowingGlyphView: NSView {
    private let glyph = CALayer()
    private let image: NSImage

    var isGrown = false {
        didSet {
            guard isGrown != oldValue else { return }
            let scale: CGFloat = isGrown ? 1.4 : 1
            let spring = CASpringAnimation(keyPath: "transform.scale")
            spring.stiffness = pow(2 * .pi / 0.25, 2)
            spring.damping = 4 * .pi * 0.7 / 0.25
            spring.fromValue = glyph.presentation()?.value(forKeyPath: "transform.scale")
            spring.toValue = scale
            spring.duration = spring.settlingDuration
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            glyph.setValue(scale, forKeyPath: "transform.scale")
            CATransaction.commit()
            glyph.add(spring, forKey: "grow")
        }
    }

    init(image: NSImage) {
        self.image = NSImage(size: image.size, flipped: false) { rect in
            image.draw(in: rect)
            NSColor.white.set()
            rect.fill(using: .sourceIn)
            return true
        }
        super.init(frame: .zero)
        wantsLayer = true
        glyph.anchorPoint = CGPoint(x: 0.85, y: 0.15)
        layer?.addSublayer(glyph)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { false }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        glyph.bounds = bounds
        glyph.position = CGPoint(x: bounds.width * 0.85, y: bounds.height * 0.15)
        glyph.contents = image.layerContents(forContentsScale: window?.backingScaleFactor ?? 2)
        CATransaction.commit()
    }
}

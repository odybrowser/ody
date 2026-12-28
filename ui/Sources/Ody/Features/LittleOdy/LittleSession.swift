import CoreGraphics
import Foundation

package struct WindowFrame: Codable, Sendable {
    package enum Anchor: Codable, Sendable { case center(CGPoint), topRight(CGPoint) }

    package var size: CGSize?
    package var anchor: Anchor

    package init(size: CGSize? = nil, anchor: Anchor) {
        self.size = size
        self.anchor = anchor
    }

    package var point: CGPoint {
        switch anchor {
        case .center(let point), .topRight(let point): point
        }
    }
}

package struct LittleBrowserSession: Codable, Sendable {
    package var id = UUID()
    package var entryPoint: LittleBrowserEntryPoint
    package var preferredFrame: WindowFrame
    package var startTime = Date.now

    package init(entryPoint: LittleBrowserEntryPoint, pointer: CGPoint, visibleFrame: CGRect) {
        self.entryPoint = entryPoint
        preferredFrame =
            entryPoint.anchorsOnPointer
            ? WindowFrame(anchor: .center(pointer))
            : WindowFrame(
                size: LittleFrames.preferredBarSize,
                anchor: .topRight(
                    CGPoint(
                        x: visibleFrame.maxX - LittleFrames.preferredMargin,
                        y: visibleFrame.maxY - LittleFrames.preferredMargin)))
    }
}

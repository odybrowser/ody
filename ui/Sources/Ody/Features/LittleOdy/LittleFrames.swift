import CoreGraphics
import Foundation

package enum LittleFrames {
    package static let barSize = CGSize(width: 490, height: 329)
    package static let defaultPageSize = CGSize(width: 1185, height: 832)
    package static let minSize = CGSize(width: 300, height: 360)
    package static let screenMargin: CGFloat = 20
    package static let cascade: CGFloat = 30
    package static let preferredBarSize = CGSize(width: 500, height: 300)
    package static let preferredMargin: CGFloat = 16

    package static func pageSize(saved: CGSize?) -> CGSize {
        guard let saved, saved.width >= minSize.width, saved.height >= minSize.height else { return defaultPageSize }
        return saved
    }

    package static func bar(under corner: CGPoint, visible: CGRect?) -> CGRect {
        constrained(
            CGRect(
                x: corner.x - barSize.width, y: corner.y - barSize.height, width: barSize.width,
                height: barSize.height),
            to: visible)
    }

    package static func cascaded(from newest: CGRect, visible: CGRect?) -> CGRect {
        constrained(newest.offsetBy(dx: cascade, dy: -cascade), to: visible)
    }

    package static func centered(_ size: CGSize, on point: CGPoint, visible: CGRect?) -> CGRect {
        constrained(
            CGRect(x: point.x - size.width / 2, y: point.y - size.height / 2, width: size.width, height: size.height),
            to: visible)
    }

    package static func constrained(_ frame: CGRect, to visible: CGRect?) -> CGRect {
        guard let visible = visible?.insetBy(dx: screenMargin, dy: screenMargin) else { return frame }
        var frame = frame
        frame.size.width = min(frame.width, visible.width)
        frame.size.height = min(frame.height, visible.height)
        frame.origin.x = min(max(frame.minX, visible.minX), visible.maxX - frame.width)
        frame.origin.y = min(max(frame.minY, visible.minY), visible.maxY - frame.height)
        return frame
    }
}

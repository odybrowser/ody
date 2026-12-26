import OdyApplication
import SwiftUI

struct PaneFrame: Equatable {
    var width: CGFloat
    var restingLength: CGFloat?
    var isVertical = false
    var isDropTarget = false
    var isFocused = false
    var inSplit = false
}

enum PaneGeometry {
    static func frames(_ shares: [Double], in area: CGRect, vertical: Bool) -> [CGRect] {
        var start: CGFloat = 0
        return PaneMetrics.lengths(shares, in: vertical ? area.height : area.width).map { length in
            defer { start += length + PaneMetrics.handle }
            return vertical
                ? CGRect(x: area.minX, y: area.minY + start, width: area.width, height: length)
                : CGRect(x: area.minX + start, y: area.minY, width: length, height: area.height)
        }
    }
}

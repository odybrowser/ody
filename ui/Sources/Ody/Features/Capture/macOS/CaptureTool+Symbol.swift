import AppKit
import OdyCapture

extension CaptureTool {
    var symbol: String {
        switch self {
        case .select: "cursorarrow"
        case .image: "photo"
        case .rectangle: "square"
        case .filledRectangle: "square.fill"
        case .ellipse: "circle"
        case .line: "line.diagonal"
        case .arrow: "arrow.up.right"
        case .text: "character"
        case .redact: "checkerboard.rectangle"
        case .spotlight: "rectangle.dashed"
        case .counter: "1.circle"
        case .pen: "scribble"
        case .highlighter: "highlighter"
        }
    }
}

extension SpotlightShape {
    var symbol: String {
        switch self {
        case .rectangle: "rectangle"
        case .rounded: "app"
        case .ellipse: "oval"
        }
    }
}

extension CaptureArrowStyle {
    var symbol: String {
        switch self {
        case .standard: "arrow.up.right"
        case .double: "arrow.up.left.and.arrow.down.right"
        case .curved: "arrow.turn.up.right"
        case .tapered: "location.north.fill"
        }
    }
}

extension CaptureBadgeStyle {
    var symbol: String {
        switch self {
        case .circle: "1.circle.fill"
        case .outline: "1.circle"
        case .square: "1.square.fill"
        }
    }
}

extension CaptureCursor {
    var cursor: NSCursor {
        switch self {
        case .arrow: return .arrow
        case .crosshair: return .crosshair
        case .move: return .openHand
        case .resize(.corner(let corner)):
            guard #available(macOS 15.0, *) else { return .pointingHand }
            let positions: [NSCursor.FrameResizePosition] = [.topLeft, .topRight, .bottomRight, .bottomLeft]
            return .frameResize(position: positions[corner % 4], directions: .all)
        case .resize(.point): return .pointingHand
        }
    }
}

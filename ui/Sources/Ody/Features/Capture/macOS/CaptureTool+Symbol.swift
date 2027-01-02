import AppKit
import OdyCapture

extension CaptureTool {
    var symbol: String {
        switch self {
        case .select: "cursorarrow"
        case .image: "photo"
        case .rectangle: "square"
        case .ellipse: "circle"
        case .arrow: "arrow.up.right"
        case .text: "character"
        case .redact: "checkerboard.rectangle"
        case .spotlight: "rectangle.dashed"
        case .pen: "scribble"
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

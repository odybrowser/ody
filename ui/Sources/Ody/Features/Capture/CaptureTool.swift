import Foundation

package enum CaptureTool: String, CaseIterable, Sendable {
    case select = "Select", image = "Image"
    case rectangle = "Rectangle", filledRectangle = "Filled Rectangle", ellipse = "Ellipse", line = "Line"
    case arrow = "Arrow", text = "Text"
    case redact = "Redact", spotlight = "Spotlight"
    case counter = "Counter", pen = "Pencil", highlighter = "Highlighter"

    package static let groups: [[CaptureTool]] = [
        [.select, .image], [.rectangle, .filledRectangle, .ellipse, .line, .arrow, .text], [.redact, .spotlight],
        [.counter, .pen, .highlighter],
    ]

    package static let essential: Set<CaptureTool> = [.select, .redact, .spotlight]

    package var kind: CaptureMark.Kind? {
        switch self {
        case .select, .image: nil
        case .rectangle, .filledRectangle: .rectangle
        case .ellipse: .ellipse
        case .line: .line
        case .arrow: .arrow
        case .text: .text
        case .redact: .redact
        case .spotlight: .spotlight
        case .counter: .counter
        case .pen: .pen
        case .highlighter: .highlighter
        }
    }

    package var drawsFreehand: Bool { self == .pen || self == .highlighter }
}

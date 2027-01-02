import Foundation

package enum CaptureTool: String, CaseIterable, Sendable {
    case select = "Select", image = "Image"
    case rectangle = "Rectangle", ellipse = "Ellipse", arrow = "Arrow", text = "Text"
    case redact = "Redact", spotlight = "Spotlight"
    case pen = "Pencil"

    package static let groups: [[CaptureTool]] = [
        [.select, .image], [.rectangle, .ellipse, .arrow, .text], [.redact, .spotlight], [.pen],
    ]

    package static let essential: Set<CaptureTool> = [.select, .redact, .spotlight]

    package var kind: CaptureMark.Kind? {
        switch self {
        case .select, .image: nil
        case .rectangle: .rectangle
        case .ellipse: .ellipse
        case .arrow: .arrow
        case .text: .text
        case .redact: .redact
        case .spotlight: .spotlight
        case .pen: .pen
        }
    }
}

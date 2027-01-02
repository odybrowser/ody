import Foundation

package struct CaptureMark: Identifiable, Equatable, Sendable {
    package enum Kind: String, CaseIterable, Sendable {
        case image = "Image", rectangle = "Rectangle", ellipse = "Ellipse", arrow = "Arrow", text = "Text"
        case pen = "Pencil", redact = "Redaction", spotlight = "Spotlight"

        package var layer: Int {
            switch self {
            case .image: 0
            case .spotlight: 1
            case .redact: 3
            default: 2
            }
        }

        package var tool: CaptureTool {
            switch self {
            case .image: .image
            case .rectangle: .rectangle
            case .ellipse: .ellipse
            case .arrow: .arrow
            case .text: .text
            case .pen: .pen
            case .redact: .redact
            case .spotlight: .spotlight
            }
        }
    }

    package let id: UUID
    package let kind: Kind
    package var points: [CGPoint]
    package var style: CaptureMarkStyle
    package var text: String
    package var asset: UUID?

    package init(
        id: UUID = UUID(), kind: Kind, points: [CGPoint], style: CaptureMarkStyle = CaptureMarkStyle(),
        text: String = "", asset: UUID? = nil
    ) {
        self.id = id
        self.kind = kind
        self.points = points
        self.style = style
        self.text = text
        self.asset = asset
    }

    package var tool: CaptureTool { kind.tool }

    package func copy() -> CaptureMark {
        CaptureMark(kind: kind, points: points, style: style, text: text, asset: asset)
    }
}

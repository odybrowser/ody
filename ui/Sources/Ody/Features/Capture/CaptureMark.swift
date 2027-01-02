import Foundation

package struct CaptureMark: Identifiable, Equatable, Sendable {
    package enum Kind: String, CaseIterable, Sendable {
        case image = "Image", rectangle = "Rectangle", ellipse = "Ellipse", line = "Line", arrow = "Arrow"
        case text = "Text", counter = "Counter", pen = "Pencil", highlighter = "Highlight"
        case redact = "Redaction", spotlight = "Spotlight"

        package var layer: Int {
            switch self {
            case .image: 0
            case .spotlight: 1
            case .redact: 3
            default: 2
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

    package var tool: CaptureTool {
        switch kind {
        case .image: .image
        case .rectangle: style.isFilled ? .filledRectangle : .rectangle
        case .ellipse: .ellipse
        case .line: .line
        case .arrow: .arrow
        case .text: .text
        case .counter: .counter
        case .pen: .pen
        case .highlighter: .highlighter
        case .redact: .redact
        case .spotlight: .spotlight
        }
    }

    package static let numbers = 0...999

    package var number: Int { Int(text) ?? 1 }

    package func copy() -> CaptureMark {
        CaptureMark(kind: kind, points: points, style: style, text: text, asset: asset)
    }
}

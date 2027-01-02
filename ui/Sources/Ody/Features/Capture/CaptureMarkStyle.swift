import Foundation

package enum SpotlightShape: String, CaseIterable, Sendable {
    case rectangle = "Rectangle", rounded = "Rounded Rectangle", ellipse = "Ellipse"
}

package enum RedactionStyle: String, CaseIterable, Sendable {
    case pixelate = "Pixelate", blur = "Blur (smooth)", blackOut = "Black Out"
}

package enum CaptureArrowStyle: String, CaseIterable, Sendable {
    case standard = "Standard", double = "Double-Ended", curved = "Curved", tapered = "Tapered"
}

package enum CaptureTextStyle: String, CaseIterable, Sendable {
    case plain = "Plain", boxed = "Boxed", outlined = "Outlined", rounded = "Rounded", monospaced = "Monospaced"
    case roundedBoxed = "Rounded Boxed", monospacedBoxed = "Monospaced Boxed"

    package var isBoxed: Bool { self == .boxed || self == .roundedBoxed || self == .monospacedBoxed }
}

package enum CaptureBadgeStyle: String, CaseIterable, Sendable {
    case circle = "Circle", outline = "Outlined Circle", square = "Rounded Square"
}

package struct CaptureMarkStyle: Equatable, Sendable {
    package static let widths: [CGFloat] = [1, 2, 3, 5, 8, 12]
    package static let fontSizes: [CGFloat] = [12, 14, 18, 24, 32, 48, 64]
    package static let badgeSizes: [CGFloat] = [4.5, 6.5, 10, 14, 21, 32]
    package static let badgeRatio: CGFloat = 1.8

    package var color = CaptureColor.orange
    package var width: CGFloat = 3
    package var isFilled = false
    package var opacity: CGFloat = 1
    package var fontSize: CGFloat = 18
    package var shape = SpotlightShape.rounded
    package var arrow = CaptureArrowStyle.standard
    package var text = CaptureTextStyle.plain
    package var badge = CaptureBadgeStyle.circle

    package init() {}

    package init(for tool: CaptureTool) {
        switch tool {
        case .highlighter:
            color = .yellow
            width = 5
            opacity = 0.5
        case .counter: fontSize = 14
        default: break
        }
    }

    package func scaled(by factor: CGFloat) -> CaptureMarkStyle {
        var next = self
        next.width *= factor
        next.fontSize *= factor
        return next
    }
}

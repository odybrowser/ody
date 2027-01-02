import Foundation

package struct CaptureColor: Hashable, Sendable {
    package let rgb: UInt32

    package init(_ rgb: UInt32) { self.rgb = rgb }

    package static let orange = CaptureColor(0xff994e)
    package static let swatches: [[(name: String, color: CaptureColor)]] = [
        [
            ("Black", CaptureColor(0x000000)), ("Yellow", CaptureColor(0xffd336)), ("Orange", orange),
            ("Red", CaptureColor(0xf53615)), ("Mint", CaptureColor(0x00ec8d)), ("Green", CaptureColor(0x0e7a01)),
        ],
        [
            ("White", CaptureColor(0xffffff)), ("Gray", CaptureColor(0xbbbbbb)), ("Magenta", CaptureColor(0xc0009f)),
            ("Cyan", CaptureColor(0x00cbf8)), ("Blue", CaptureColor(0x3239fb)),
        ],
    ]

    package var name: String { Self.swatches.joined().first { $0.color == self }?.name ?? "Custom" }
    package var takesLightInk: Bool { ["Black", "Blue", "Green", "Magenta"].contains(name) }
}

package enum SpotlightShape: String, CaseIterable, Sendable {
    case rectangle = "Rectangle", rounded = "Rounded Rectangle", ellipse = "Ellipse"
}

package enum RedactionStyle: String, CaseIterable, Sendable {
    case pixelate = "Pixelate", blur = "Blur (smooth)", blackOut = "Black Out"
}

package struct CaptureMarkStyle: Equatable, Sendable {
    package static let widths: [CGFloat] = [1, 2, 3, 5, 8, 12]
    package static let fontSizes: [CGFloat] = [12, 14, 18, 24, 32, 48, 64]

    package var color = CaptureColor.orange
    package var width: CGFloat = 3
    package var isFilled = false
    package var opacity: CGFloat = 1
    package var fontSize: CGFloat = 18
    package var shape = SpotlightShape.rounded

    package init() {}

    package func scaled(by factor: CGFloat) -> CaptureMarkStyle {
        var next = self
        next.width *= factor
        next.fontSize *= factor
        return next
    }
}

import Foundation

package struct CaptureColor: Hashable, Sendable {
    package let rgb: UInt32

    package init(_ rgb: UInt32) { self.rgb = rgb }

    package static let orange = CaptureColor(0xff994e)
    package static let yellow = CaptureColor(0xffd336)
    package static let swatches: [[(name: String, color: CaptureColor)]] = [
        [
            ("Black", CaptureColor(0x000000)), ("Yellow", yellow), ("Orange", orange),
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

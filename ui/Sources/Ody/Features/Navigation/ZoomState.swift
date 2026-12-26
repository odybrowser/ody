package struct ZoomState: Equatable, Sendable {
    package static let presets: [Float] = [
        0.25, 0.33, 0.5, 0.67, 0.75, 0.8, 0.9, 1, 1.1, 1.25, 1.5, 1.75, 2, 2.5, 3, 4, 5,
    ]

    package private(set) var cursor = ZoomState.presets.firstIndex(of: 1)!

    package init() {}

    package init(factor: Float) {
        cursor = Self.presets.indices.min { abs(Self.presets[$0] - factor) < abs(Self.presets[$1] - factor) }!
    }

    package var factor: Float { Self.presets[cursor] }
    package var percent: Int { Int(factor * 100) }
    package var isAtMin: Bool { cursor == 0 }
    package var isAtMax: Bool { cursor == Self.presets.count - 1 }
    package var isActualSize: Bool { factor == 1 }

    package mutating func zoomIn() { cursor = min(cursor + 1, Self.presets.count - 1) }
    package mutating func zoomOut() { cursor = max(cursor - 1, 0) }
}

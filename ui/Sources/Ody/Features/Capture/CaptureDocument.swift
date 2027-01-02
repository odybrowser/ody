import Foundation

package struct CaptureEffects: Equatable, Sendable {
    package static let backdropRange: ClosedRange<CGFloat> = 0.05...0.9
    package static let strengthRange: ClosedRange<CGFloat> = 3...30

    package var backdrop: CGFloat = 0.64
    package var redaction = RedactionStyle.pixelate
    package var strength: CGFloat = 10

    package init() {}
}

package struct CaptureDocument: Equatable, Sendable {
    package var marks: [CaptureMark] = []
    package var effects = CaptureEffects()

    package init() {}

    package subscript(id: UUID?) -> CaptureMark? {
        get { marks.first { $0.id == id } }
        set {
            guard let index = marks.firstIndex(where: { $0.id == id }) else { return }
            if let newValue { marks[index] = newValue } else { marks.remove(at: index) }
        }
    }

    package var ordered: [CaptureMark] {
        marks.enumerated().sorted { ($0.element.kind.layer, $0.offset) < ($1.element.kind.layer, $1.offset) }
            .map(\.element)
    }

    package func marks(of kind: CaptureMark.Kind) -> [CaptureMark] { marks.filter { $0.kind == kind } }

    package mutating func insert(_ mark: CaptureMark, inheriting defaults: CaptureEffects) {
        if mark.kind == .spotlight, marks(of: .spotlight).isEmpty { effects.backdrop = defaults.backdrop }
        if mark.kind == .redact, marks(of: .redact).isEmpty {
            effects.redaction = defaults.redaction
            effects.strength = defaults.strength
        }
        marks.append(mark)
    }

    package func redacts(_ mark: CaptureMark) -> Bool {
        marks(of: .redact).contains { $0.bounds.intersects(mark.bounds) }
    }

    package func name(of mark: CaptureMark) -> String {
        let place = marks(of: mark.kind).firstIndex { $0.id == mark.id } ?? 0
        return "\(mark.kind.rawValue) \(place + 1)"
    }

    package func mark(at point: CGPoint, tolerance: CGFloat, only kind: CaptureMark.Kind? = nil) -> UUID? {
        ordered.last { (kind == nil || $0.kind == kind) && $0.contains(point, tolerance: tolerance) }?.id
    }
}

import Foundation

package struct CaptureProject: Codable, Equatable, Sendable {
    package static let current = 1

    package enum Failure: Error { case missing, unreadable }

    package struct Mark: Codable, Equatable, Sendable {
        var id: UUID
        var kind: String
        var points: [CGPoint]
        var text: String
        var asset: UUID?
        var color: UInt32
        var width: CGFloat
        var isFilled: Bool
        var opacity: CGFloat
        var fontSize: CGFloat
        var shape: String
        var arrow: String
        var textStyle: String
        var badge: String
    }

    package var version = CaptureProject.current
    package var unit: CGFloat
    package var backdrop: CGFloat
    package var redaction: String
    package var strength: CGFloat
    package var marks: [Mark]

    package init(_ document: CaptureDocument, unit: CGFloat) {
        self.unit = unit
        backdrop = document.effects.backdrop
        redaction = Self.name(document.effects.redaction)
        strength = document.effects.strength
        marks = document.marks.map { mark in
            Mark(
                id: mark.id, kind: Self.name(mark.kind), points: mark.points, text: mark.text, asset: mark.asset,
                color: mark.style.color.rgb, width: mark.style.width, isFilled: mark.style.isFilled,
                opacity: mark.style.opacity, fontSize: mark.style.fontSize, shape: Self.name(mark.style.shape),
                arrow: Self.name(mark.style.arrow), textStyle: Self.name(mark.style.text),
                badge: Self.name(mark.style.badge))
        }
    }

    package func document() throws -> CaptureDocument {
        guard version <= Self.current else { throw Failure.unreadable }
        var document = CaptureDocument()
        document.effects.backdrop = backdrop
        document.effects.redaction = try Self.value(redaction)
        document.effects.strength = strength
        document.marks = try marks.map { stored in
            var style = CaptureMarkStyle()
            style.color = CaptureColor(stored.color)
            style.width = stored.width
            style.isFilled = stored.isFilled
            style.opacity = stored.opacity
            style.fontSize = stored.fontSize
            style.shape = try Self.value(stored.shape)
            style.arrow = try Self.value(stored.arrow)
            style.text = try Self.value(stored.textStyle)
            style.badge = try Self.value(stored.badge)
            let kind: CaptureMark.Kind = try Self.value(stored.kind)
            guard stored.points.count >= (kind == .pen || kind == .highlighter ? 1 : 2),
                stored.points.allSatisfy({ $0.x.isFinite && $0.y.isFinite })
            else { throw Failure.unreadable }
            return CaptureMark(
                id: stored.id, kind: kind, points: stored.points, style: style, text: stored.text,
                asset: stored.asset)
        }
        return document
    }

    private static func name<Value>(_ value: Value) -> String { String(describing: value) }

    private static func value<Value: CaseIterable>(_ name: String) throws -> Value {
        guard let value = Value.allCases.first(where: { self.name($0) == name }) else { throw Failure.unreadable }
        return value
    }
}

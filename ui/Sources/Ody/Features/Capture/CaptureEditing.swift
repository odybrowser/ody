import Foundation

package struct CaptureDefaults: Sendable {
    package var styles: [CaptureTool: CaptureMarkStyle] = [:]
    package var effects = CaptureEffects()

    package init() {}
}

package struct CaptureEditing {
    package internal(set) var document: CaptureDocument
    package internal(set) var selection: UUID?
    package internal(set) var holdsSelection = false
    package internal(set) var textEditing: UUID?
    package internal(set) var tool = CaptureTool.select
    package internal(set) var isCanvasLocked = true
    package var defaults: CaptureDefaults
    package let size: CGSize
    package let unit: CGFloat
    let measure: (String, CGFloat) -> CGSize
    var history = CaptureHistory()
    var gesture: CaptureGesture?

    package init(
        document: CaptureDocument, size: CGSize, unit: CGFloat, defaults: CaptureDefaults,
        measure: @escaping (String, CGFloat) -> CGSize
    ) {
        self.document = document
        self.size = size
        self.unit = unit
        self.defaults = defaults
        self.measure = measure
    }

    package var selected: CaptureMark? { document[selection] }
    package var context: CaptureMark.Kind? { selected?.kind ?? tool.kind }
    package var canUndo: Bool { history.canUndo }
    package var canRedo: Bool { history.canRedo }
    package var locksCanvas: Bool { tool == .pen && isCanvasLocked }

    package var style: CaptureMarkStyle {
        selected?.style.scaled(by: 1 / unit) ?? defaults.styles[tool] ?? CaptureMarkStyle()
    }

    package var effects: CaptureEffects {
        var effects = defaults.effects
        if !document.marks(of: .spotlight).isEmpty { effects.backdrop = document.effects.backdrop }
        if !document.marks(of: .redact).isEmpty {
            effects.redaction = document.effects.redaction
            effects.strength = document.effects.strength
        }
        return effects
    }

    package mutating func choose(_ next: CaptureTool) {
        endText()
        tool = next
        if let kind = next.kind, selected?.kind != kind || locksCanvas { select(nil) }
    }

    package mutating func toggleCanvasLock() {
        isCanvasLocked.toggle()
        if locksCanvas { select(nil) }
    }

    package mutating func select(_ id: UUID?, holding: Bool = false) {
        if id != textEditing { endText() }
        selection = document[id]?.id
        holdsSelection = holding && selection != nil
    }

    package mutating func pick(_ id: UUID) {
        endText()
        tool = .select
        select(id, holding: true)
    }

    package mutating func beginChange() { history.begin(document) }
    package mutating func endChange() { history.commit(document) }

    mutating func edit(_ change: (inout CaptureDocument) -> Void) {
        let wasOpen = history.isOpen
        history.begin(document)
        change(&document)
        if !wasOpen { history.commit(document) }
    }

    package mutating func restyle(_ change: (inout CaptureMarkStyle) -> Void) {
        var next = style
        change(&next)
        if let tool = selected?.tool ?? (tool.kind == nil ? nil : tool) { defaults.styles[tool] = next }
        guard var mark = selected else { return }
        mark.style = next.scaled(by: unit)
        if mark.kind == .text {
            mark.points = textPoints(mark)
            mark = mark.moved(by: .zero, in: size)
        }
        edit { $0[mark.id] = mark }
    }

    package mutating func setEffects(_ change: (inout CaptureEffects) -> Void) {
        var next = effects
        change(&next)
        defaults.effects = next
        let spotlit = !document.marks(of: .spotlight).isEmpty
        let redacted = !document.marks(of: .redact).isEmpty
        edit { document in
            if spotlit { document.effects.backdrop = next.backdrop }
            if redacted {
                document.effects.redaction = next.redaction
                document.effects.strength = next.strength
            }
        }
    }

    package mutating func place(_ asset: UUID, in frame: CGRect) {
        endText()
        var style = defaults.styles[.image] ?? CaptureMarkStyle()
        style.isFilled = false
        let mark = CaptureMark(
            kind: .image, points: [frame.origin, CGPoint(x: frame.maxX, y: frame.maxY)], style: style, asset: asset)
        let effects = defaults.effects
        edit { $0.insert(mark, inheriting: effects) }
        tool = .select
        select(mark.id)
    }

    package mutating func reset(_ id: UUID, to size: CGSize) {
        guard var mark = document[id] else { return }
        let center = CGPoint(x: mark.bounds.midX, y: mark.bounds.midY)
        let scale = min(1, self.size.width / size.width, self.size.height / size.height)
        let half = CGSize(width: size.width * scale / 2, height: size.height * scale / 2)
        mark.points = [
            CGPoint(x: center.x - half.width, y: center.y - half.height),
            CGPoint(x: center.x + half.width, y: center.y + half.height),
        ]
        let image = self.size
        edit { $0[id] = mark.moved(by: .zero, in: image) }
    }

    package mutating func delete(_ id: UUID) {
        if textEditing == id { textEditing = nil }
        edit { $0[id] = nil }
        if selection == id { select(nil) }
    }

    package mutating func duplicate(_ id: UUID) {
        guard let mark = document[id] else { return }
        endText()
        let copy = mark.copy().moved(by: CGSize(width: 12 * unit, height: 12 * unit), in: size)
        let effects = defaults.effects
        edit { $0.insert(copy, inheriting: effects) }
        select(copy.id)
    }

    package mutating func move(_ id: UUID, by delta: CGSize) {
        guard let moved = document[id]?.moved(by: delta, in: size) else { return }
        edit { $0[id] = moved }
    }

    package mutating func scale(_ id: UUID, by factor: CGFloat) {
        guard let mark = document[id], mark.handles.count > 1 else { return }
        let grip = mark.handles[mark.handles.count == 4 ? 2 : 1]
        let anchor = mark.handles[0].at
        let point = CGPoint(
            x: anchor.x + (grip.at.x - anchor.x) * factor, y: anchor.y + (grip.at.y - anchor.y) * factor)
        let scaled = mark.resized(grip.handle, to: clamped(point), constrained: false, in: size, measure: measure)
        edit { $0[id] = scaled }
    }

    package mutating func undo() {
        settle()
        guard let previous = history.undo(from: document) else { return }
        document = previous
        select(selection)
    }

    package mutating func redo() {
        settle()
        guard let next = history.redo(from: document) else { return }
        document = next
        select(selection)
    }

    package mutating func settle() {
        gesture = nil
        endText()
        history.commit(document)
    }

    func clamped(_ point: CGPoint) -> CGPoint {
        CGPoint(x: min(size.width, max(0, point.x)), y: min(size.height, max(0, point.y)))
    }

    func textPoints(_ mark: CaptureMark) -> [CGPoint] {
        let origin = mark.bounds.origin
        let size = CaptureMark.textSize(mark.text, mark.style.fontSize, measure)
        return [origin, CGPoint(x: origin.x + size.width, y: origin.y + size.height)]
    }
}

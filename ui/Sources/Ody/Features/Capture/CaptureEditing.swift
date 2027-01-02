import Foundation

package struct CaptureDefaults: Sendable {
    package var styles: [CaptureTool: CaptureMarkStyle] = [:]
    package var effects = CaptureEffects()

    package init() {}

    package func style(for tool: CaptureTool) -> CaptureMarkStyle {
        var style = styles[tool] ?? CaptureMarkStyle(for: tool)
        if tool.kind == .rectangle { style.isFilled = tool == .filledRectangle }
        return style
    }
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
    let measure: (String, CaptureMarkStyle) -> CGSize
    var history = CaptureHistory()
    var gesture: CaptureGesture?
    var copied: CaptureMark?
    var pastes = 0

    package init(
        document: CaptureDocument, size: CGSize, unit: CGFloat, defaults: CaptureDefaults,
        measure: @escaping (String, CaptureMarkStyle) -> CGSize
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
    package var locksCanvas: Bool { tool.drawsFreehand && isCanvasLocked }

    package var style: CaptureMarkStyle {
        selected?.style.scaled(by: 1 / unit) ?? defaults.style(for: tool)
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
        switch mark.kind {
        case .text:
            mark.points = textPoints(mark)
            mark = mark.moved(by: .zero, in: size)
        case .arrow: mark = mark.bent(in: size)
        case .counter:
            let center = CGPoint(x: mark.bounds.midX, y: mark.bounds.midY)
            mark.points = CaptureMark.badge(at: center, fontSize: mark.style.fontSize)
            mark = mark.moved(by: .zero, in: size)
        default: break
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
        let size = CaptureMark.textSize(mark.text, mark.style, measure)
        return [origin, CGPoint(x: origin.x + size.width, y: origin.y + size.height)]
    }
}

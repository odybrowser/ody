import Foundation

package struct CapturePointer: Sendable {
    package var point: CGPoint
    package var scale: CGFloat
    package var constrains: Bool
    package var duplicates: Bool

    package init(point: CGPoint, scale: CGFloat, constrains: Bool = false, duplicates: Bool = false) {
        self.point = point
        self.scale = scale
        self.constrains = constrains
        self.duplicates = duplicates
    }
}

package enum CaptureCursor: Equatable, Sendable { case arrow, crosshair, move, resize(CaptureMark.Handle) }

enum CaptureGesture {
    case pending(start: CGPoint, move: UUID?, pick: UUID?)
    case moving(CaptureMark, from: CGPoint)
    case resizing(CaptureMark, CaptureMark.Handle, pull: CGSize)
    case creating(UUID, from: CGPoint)
}

extension CaptureEditing {
    package var isDragging: Bool {
        if case .pending = gesture { return false }
        return gesture != nil
    }

    package func cursor(at point: CGPoint, scale: CGFloat) -> CaptureCursor {
        if let grip = selected?.grip(at: point, radius: 9 / scale, spread: CaptureMark.gripSpread / scale, in: size) {
            return .resize(grip.handle)
        }
        guard let kind = tool.kind else {
            return document.mark(at: point, tolerance: 6 / scale) == nil ? .arrow : .move
        }
        return locksCanvas || document.mark(at: point, tolerance: 6 / scale, only: kind) == nil ? .crosshair : .move
    }

    package mutating func press(_ pointer: CapturePointer) -> Bool {
        settle()
        history.begin(document)
        let point = pointer.point
        let reach = 6 / pointer.scale
        if let mark = selected,
            let grip = mark.grip(
                at: point, radius: 9 / pointer.scale, spread: CaptureMark.gripSpread / pointer.scale, in: size)
        {
            gesture = .resizing(mark, grip.handle, pull: grip.pull)
            return true
        }
        let front = document.mark(at: point, tolerance: reach)
        guard let kind = tool.kind else {
            let held = holdsSelection && selected?.contains(point, tolerance: reach) == true ? selection : nil
            if held == nil { select(front) }
            gesture = .pending(start: point, move: held ?? front, pick: front)
            return held != nil || front != nil
        }
        let same = locksCanvas ? nil : document.mark(at: point, tolerance: reach, only: kind)
        if let same { select(same) }
        gesture = .pending(start: point, move: same, pick: same ?? front)
        return true
    }

    package mutating func drag(_ pointer: CapturePointer) {
        let point = pointer.point
        switch gesture {
        case .pending(let start, let move, _):
            guard hypot(point.x - start.x, point.y - start.y) * pointer.scale >= 3 else { return }
            if var mark = document[move] {
                if pointer.duplicates {
                    mark = mark.copy()
                    document.insert(mark, inheriting: defaults.effects)
                }
                select(mark.id, holding: holdsSelection && !pointer.duplicates)
                gesture = .moving(mark, from: start)
            } else if tool == .text {
                return
            } else if tool == .counter {
                let mark = badge(at: start)
                document.insert(mark, inheriting: defaults.effects)
                select(mark.id)
                gesture = .moving(mark, from: start)
            } else if let kind = tool.kind {
                let origin = clamped(start)
                let mark = CaptureMark(kind: kind, points: [origin, origin], style: newStyle)
                document.insert(mark, inheriting: defaults.effects)
                select(nil)
                gesture = .creating(mark.id, from: origin)
            } else {
                gesture = nil
                return
            }
            drag(pointer)
        case .moving(let original, let start):
            var delta = CGSize(width: point.x - start.x, height: point.y - start.y)
            if pointer.constrains {
                if abs(delta.width) > abs(delta.height) { delta.height = 0 } else { delta.width = 0 }
            }
            document[original.id] = original.moved(by: delta, in: size)
        case .resizing(let original, let handle, let pull):
            let target = CGPoint(x: point.x + pull.width, y: point.y + pull.height)
            document[original.id] = original.resized(
                handle, to: clamped(target), constrained: pointer.constrains, in: size, measure: measure)
        case .creating(let id, let start):
            guard var mark = document[id] else { return }
            let end = clamped(point)
            switch mark.kind {
            case .pen: mark.points.append(end)
            case .highlighter where !pointer.constrains: mark.points.append(end)
            case .arrow, .line, .highlighter:
                mark.points = [start, pointer.constrains ? clamped(CaptureMark.snapped(end, around: start)) : end]
                mark = mark.bent(in: size)
            default:
                mark.points = [start, start]
                mark = mark.resized(.corner(2), to: end, constrained: pointer.constrains, in: size, measure: measure)
            }
            document[id] = mark
        case nil: break
        }
    }

    package mutating func release() -> UUID? {
        let finished = gesture
        gesture = nil
        var editing: UUID?
        switch finished {
        case .pending(let start, let move, let pick):
            if tool.kind == nil {
                select(pick)
            } else if move == nil {
                let origin = clamped(start)
                switch tool {
                case .text:
                    var mark = CaptureMark(kind: .text, points: [origin, origin], style: newStyle)
                    mark.points = textPoints(mark)
                    document.insert(mark, inheriting: defaults.effects)
                    editing = mark.id
                case .pen, .highlighter:
                    let mark = CaptureMark(
                        kind: tool == .pen ? .pen : .highlighter, points: [origin, origin],
                        style: newStyle)
                    document.insert(mark, inheriting: defaults.effects)
                    select(locksCanvas ? nil : mark.id)
                case .counter:
                    let mark = badge(at: start)
                    document.insert(mark, inheriting: defaults.effects)
                    select(mark.id)
                default:
                    if pick != nil { tool = .select }
                    select(pick)
                }
            }
        case .creating(let id, _):
            if document[id]?.isEmpty == true { document[id] = nil }
            if let mark = document[id], mark.kind == .pen || mark.kind == .highlighter {
                document[id] = mark.simplified(tolerance: 0.75 * unit)
            }
            select(locksCanvas ? nil : id)
        default: break
        }
        if let editing { beginText(editing) } else { history.commit(document) }
        return editing
    }

    private var newStyle: CaptureMarkStyle { defaults.style(for: tool).scaled(by: unit) }

    private func badge(at point: CGPoint) -> CaptureMark {
        let style = newStyle
        let next = min(CaptureMark.numbers.upperBound, (document.marks(of: .counter).map(\.number).max() ?? 0) + 1)
        return CaptureMark(
            kind: .counter, points: CaptureMark.badge(at: clamped(point), fontSize: style.fontSize), style: style,
            text: "\(next)"
        ).moved(by: .zero, in: size)
    }
}

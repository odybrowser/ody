import Foundation

extension CaptureEditing {
    package mutating func place(_ asset: UUID, in frame: CGRect) {
        endText()
        let style = defaults.style(for: .image)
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

    package var canPaste: Bool { copied != nil }

    package mutating func copy(_ id: UUID) {
        guard let mark = document[id] else { return }
        endText()
        copied = mark
        pastes = 0
    }

    package mutating func cut(_ id: UUID) {
        copy(id)
        delete(id)
    }

    package mutating func paste() {
        guard let copied else { return }
        endText()
        pastes += 1
        let offset = 12 * unit * CGFloat(pastes)
        let mark = copied.copy().moved(by: CGSize(width: offset, height: offset), in: size)
        let effects = defaults.effects
        edit { $0.insert(mark, inheriting: effects) }
        if locksCanvas || (tool.kind != nil && tool.kind != mark.kind) { tool = .select }
        select(mark.id)
    }

    package mutating func renumber(_ id: UUID, by step: Int) {
        guard var mark = document[id], mark.kind == .counter else { return }
        let range = CaptureMark.numbers
        mark.text = "\(min(range.upperBound, max(range.lowerBound, mark.number + step)))"
        edit { $0[id] = mark }
    }
}

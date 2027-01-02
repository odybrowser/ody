import Foundation

extension CaptureEditing {
    package func text(at point: CGPoint, scale: CGFloat) -> UUID? {
        document.mark(at: point, tolerance: 3 / scale, only: .text)
    }

    package mutating func beginText(_ id: UUID) {
        guard document[id]?.kind == .text else { return }
        if textEditing != id { endText() }
        selection = id
        history.begin(document)
        textEditing = id
    }

    package mutating func setText(_ value: String) {
        guard var mark = document[textEditing] else { return }
        history.begin(document)
        mark.text = value
        mark.points = textPoints(mark)
        document[mark.id] = mark.moved(by: .zero, in: size)
    }

    package mutating func endText() {
        guard let id = textEditing else { return }
        textEditing = nil
        if document[id]?.text.isEmpty == true {
            document[id] = nil
            if selection == id { selection = nil }
        }
        history.commit(document)
    }
}

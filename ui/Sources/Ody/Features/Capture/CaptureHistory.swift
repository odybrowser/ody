import Foundation

package struct CaptureHistory: Sendable {
    private var past: [CaptureDocument] = []
    private var future: [CaptureDocument] = []
    private var baseline: CaptureDocument?

    package init() {}

    package var isOpen: Bool { baseline != nil }
    package var canUndo: Bool { !past.isEmpty }
    package var canRedo: Bool { !future.isEmpty }

    package mutating func begin(_ document: CaptureDocument) {
        if baseline == nil { baseline = document }
    }

    package mutating func commit(_ document: CaptureDocument) {
        guard let before = baseline else { return }
        baseline = nil
        guard before != document else { return }
        past.append(before)
        future = []
    }

    package mutating func undo(from document: CaptureDocument) -> CaptureDocument? {
        guard let previous = past.popLast() else { return nil }
        future.append(document)
        return previous
    }

    package mutating func redo(from document: CaptureDocument) -> CaptureDocument? {
        guard let next = future.popLast() else { return nil }
        past.append(document)
        return next
    }
}

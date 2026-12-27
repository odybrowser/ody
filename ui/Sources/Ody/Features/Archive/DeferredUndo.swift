import Foundation
import OdyApplication

@MainActor
package final class DeferredUndo: UndoRegistering {
    package var target: (any UndoRegistering)?

    package init() {}

    package func register(_ name: String, id: UUID, _ action: @escaping @MainActor () -> Void) {
        target?.register(name, id: id, action)
    }

    package func keep(_ name: String, id: UUID, _ action: @escaping @MainActor () -> Void) {
        target?.keep(name, id: id, action)
    }

    package func remove(id: UUID) { target?.remove(id: id) }

    package func removeAll() { target?.removeAll() }

    package func grouped(_ body: () -> Void) {
        guard let target else { return body() }
        target.grouped(body)
    }
}

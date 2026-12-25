import AppKit
import OdyApplication

@MainActor
final class WindowUndoRegistrar: UndoRegistering {
    private final class Target {}

    private weak var manager: UndoManager?
    private var targets: [UUID: Target] = [:]

    init(_ manager: UndoManager?) {
        self.manager = manager
    }

    func register(_ name: String, id: UUID, _ action: @escaping @MainActor () -> Void) {
        guard let manager else { return }
        let target = Target()
        targets[id] = target
        manager.beginUndoGrouping()
        manager.registerUndo(withTarget: target) { [weak self] _ in
            self?.targets[id] = nil
            action()
        }
        manager.endUndoGrouping()
        manager.setActionName(name)
    }

    func remove(id: UUID) {
        guard let target = targets.removeValue(forKey: id) else { return }
        manager?.removeAllActions(withTarget: target)
    }

    func removeAll() {
        for target in targets.values { manager?.removeAllActions(withTarget: target) }
        targets.removeAll()
    }
}

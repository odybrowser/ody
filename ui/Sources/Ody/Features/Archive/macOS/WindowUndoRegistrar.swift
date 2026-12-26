import AppKit
import OdyApplication

@MainActor
final class WindowUndoRegistrar: UndoRegistering {
    private final class Target {}

    private weak var manager: UndoManager?
    private var targets: [UUID: Target] = [:]
    private var registrations = 0

    init(_ manager: UndoManager?) {
        self.manager = manager
    }

    func register(_ name: String, id: UUID, _ action: @escaping @MainActor () -> Void) {
        guard let manager else { return }
        let target = Target()
        targets[id] = target
        registrations += 1
        manager.beginUndoGrouping()
        manager.registerUndo(withTarget: target) { [weak self] _ in
            self?.targets[id] = nil
            let before = self?.registrations
            action()
            if before == self?.registrations { self?.dropEmptyRedo() }
        }
        manager.endUndoGrouping()
        manager.setActionName(name)
    }

    private func dropEmptyRedo() {
        guard let manager, manager.isRedoing else { return }
        let placeholder = Target()
        manager.registerUndo(withTarget: placeholder) { _ in }
        Task { @MainActor [weak manager] in manager?.removeAllActions(withTarget: placeholder) }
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

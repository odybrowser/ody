import AppKit
import OdyApplication

@MainActor
final class WindowUndoRegistrar: NSObject, UndoRegistering {
    private final class Target {}

    private weak var manager: UndoManager?
    private var targets: [UUID: Target] = [:]
    private var kept: [UUID: Target] = [:]
    private var registrations = 0

    init(_ manager: UndoManager?) {
        self.manager = manager
        super.init()
        guard let manager else { return }
        NotificationCenter.default.addObserver(
            self, selector: #selector(bringBack), name: .NSUndoManagerCheckpoint, object: manager)
    }

    func register(_ name: String, id: UUID, _ action: @escaping @MainActor () -> Void) {
        guard let manager else { return }
        bringBack()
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

    func keep(_ name: String, id: UUID, _ action: @escaping @MainActor () -> Void) {
        guard let manager, manager.isUndoing else { return register(name, id: id, action) }
        let again = Target()
        kept[id] = again
        manager.registerUndo(withTarget: again) { [weak self] _ in self?.register(name, id: id, action) }
        Task { @MainActor [weak self] in self?.bringBack() }
    }

    @objc private func bringBack(_: Notification? = nil) {
        guard let manager, !kept.isEmpty, !manager.isUndoing, !manager.isRedoing, manager.groupingLevel == 0
        else { return }
        let waiting = kept
        kept.removeAll()
        withExtendedLifetime(waiting) {
            if manager.canRedo { manager.redo() }
        }
    }

    private func dropEmptyRedo() {
        guard let manager, manager.isRedoing else { return }
        let placeholder = Target()
        manager.registerUndo(withTarget: placeholder) { _ in }
        Task { @MainActor [weak manager] in manager?.removeAllActions(withTarget: placeholder) }
    }

    func grouped(_ body: () -> Void) {
        guard let manager else { return body() }
        bringBack()
        manager.beginUndoGrouping()
        body()
        manager.endUndoGrouping()
    }

    func remove(id: UUID) {
        for target in [targets.removeValue(forKey: id), kept.removeValue(forKey: id)] {
            target.map { manager?.removeAllActions(withTarget: $0) }
        }
    }

    func removeAll() {
        for target in Array(targets.values) + Array(kept.values) { manager?.removeAllActions(withTarget: target) }
        targets.removeAll()
        kept.removeAll()
    }
}

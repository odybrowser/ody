import AppKit
import OdyApplication

extension ApplicationDelegate {
    func connectStorageNotice() {
        let coordinator = app.storage.coordinator
        let health = coordinator.health
        health.present = { [weak self, storageNotice] in self?.quit.isActive != true && storageNotice.present($0) }
        health.clear = { [storageNotice] in storageNotice.dismiss() }
        health.repeated = { [storageNotice] in storageNotice.repeated() }
        storageNotice.retry = {
            guard !coordinator.flush() else { return }
            Task { @MainActor in health.remind() }
        }
    }
}

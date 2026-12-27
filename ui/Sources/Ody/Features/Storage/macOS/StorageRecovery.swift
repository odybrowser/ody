import Foundation
import OdyApplication
import OdyPersistence

struct RecoveryPoint {
    let label: String
    let restore: () throws -> Void
}

enum StorageRecovery {
    static func points(in directory: URL) -> [RecoveryPoint] {
        let layout = StorageLayout(dataDirectory: directory)
        let backups = BackupStore(layout: layout)
        return backups.list().compactMap { backup in
            guard let read = try? backups.read(backup) else { return nil }
            let contents = RestoreOutline.contents(directory: read.directory, contexts: read.contexts)
            let when = backup.date.formatted(date: .abbreviated, time: .standard)
            return RecoveryPoint(label: "\(when) · \(contents.summary)") { try restore(backup, in: layout) }
        }
    }

    private static func restore(_ backup: StoredBackup, in layout: StorageLayout) throws {
        var current: UUID?
        do {
            current = try StorageSelection.read(layout)?.generation
        } catch {
            let aside = layout.root.appendingPathComponent("selection.unreadable-\(backup.id).json")
            try FileManager.default.moveItem(at: layout.selection, to: aside)
        }
        PendingImport.clear(layout)
        _ = try RestoreOperation.restore(backup, layout: layout, replacing: current) { nil }
    }
}

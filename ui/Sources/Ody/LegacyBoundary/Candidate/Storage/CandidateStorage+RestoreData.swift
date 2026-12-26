import OdyApplication
import OdyPersistence

extension CandidateStorage {
    var restoreData: RestoreDataSource {
        RestoreDataSource(
            points: { [backups] in
                backups.list().map { backup in
                    let read = try? backups.read(backup)
                    return RestorePoint(
                        id: backup.id, date: backup.date,
                        contents: read.map { RestoreOutline.contents(directory: $0.directory, contexts: $0.contexts) })
                }
            },
            current: { [stores] in
                RestoreOutline.contents(
                    directory: stores.directory.references, contexts: stores.regularStores.map(\.records)
                ).summary
            },
            restore: { [unowned self] point in
                guard let backup = backups.list().first(where: { $0.id == point.id }) else {
                    throw CandidateStorageFailure.noBackup
                }
                _ = try restore(backup)
            })
    }
}

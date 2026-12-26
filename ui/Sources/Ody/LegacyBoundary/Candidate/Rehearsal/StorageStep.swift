#if DEBUG
    import Foundation
    import OdyApplication
    import OdyDomain

    enum StorageStep: Decodable {
        case storage(label: String)
        case captureStorage
        case flushStorage
        case setWritePolicy(delay: Int?, maximumWait: Int?, retryDelay: Int?, pendingLimit: Int?)
        case armFault(database: String, kind: String, times: Int?)
        case lockStorage(locked: Bool)
        case reimport
        case openContext(profile: ProfileID)
        case transfer(step: String, move: MoveID?, request: TransferRequest?, as: String?)
        case recoverTransfers
        case crash
        case backup(reason: String?, as: String?)
        case damageBackup(backup: String, mode: String)
        case restoreBackup(backup: String, direct: Bool?)
        case reopenClosedWindow(window: WindowID?)

        static func handles(_ name: String) -> Bool { CodingKeys(stringValue: name) != nil }
    }
#endif

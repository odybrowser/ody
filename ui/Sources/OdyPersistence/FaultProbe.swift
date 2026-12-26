import Foundation
import GRDB

package final class FaultProbe: @unchecked Sendable {
    package enum Kind: String, Sendable, Codable {
        case fail
        case kill
    }

    package static let shared = FaultProbe()

    private let lock = NSLock()
    private var armed: [String: (kind: Kind, remaining: Int)] = [:]
    private var count = 0

    package var fired: Int { lock.withLock { count } }

    #if DEBUG
        package func arm(_ database: String, kind: Kind, times: Int) {
            lock.withLock { armed[database] = (kind, times) }
        }

        package func disarm() {
            lock.withLock { armed.removeAll() }
        }
    #endif

    func prepare(_ database: String, _ db: Database) throws {
        guard lock.withLock({ armed[database]?.kind }) == .kill else { return }
        try db.execute(sql: "PRAGMA cache_spill = 4; PRAGMA cache_size = 4")
    }

    func check(_ database: String) throws {
        let kind: Kind? = lock.withLock {
            guard let entry = armed[database], entry.remaining > 0 else { return nil }
            armed[database] = entry.remaining > 1 ? (entry.kind, entry.remaining - 1) : nil
            count += 1
            return entry.kind
        }
        switch kind {
        case .fail: throw StorageFault.injected
        case .kill: kill(getpid(), SIGKILL)
        case nil: break
        }
    }
}

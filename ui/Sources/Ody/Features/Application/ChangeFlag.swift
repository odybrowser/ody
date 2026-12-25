import Foundation

package final class ChangeFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var isRaised = true

    package init() {}

    package func raise() {
        lock.withLock { isRaised = true }
    }

    package func lower() -> Bool {
        lock.withLock {
            defer { isRaised = false }
            return isRaised
        }
    }
}

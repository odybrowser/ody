@MainActor
package final class ControllerLifetime {
    private var tasks: [AnyHashable: Task<Void, Never>] = [:]
    package private(set) var hasEnded = false

    package init() {}

    package func run(_ key: AnyHashable, _ operation: @escaping @MainActor () async -> Void) {
        guard !hasEnded else { return }
        tasks.removeValue(forKey: key)?.cancel()
        tasks[key] = Task { await operation() }
    }

    package func cancel(_ key: AnyHashable) {
        tasks.removeValue(forKey: key)?.cancel()
    }

    package func end() {
        hasEnded = true
        tasks.values.forEach { $0.cancel() }
        tasks.removeAll()
    }
}

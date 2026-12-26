@MainActor
package final class SerialGate {
    private var isBusy = false
    private var waiting: [CheckedContinuation<Void, Never>] = []

    package init() {}

    package var isIdle: Bool { !isBusy }
    package var queued: Int { waiting.count }

    package func run<Result>(_ operation: () async -> Result) async -> Result {
        if isBusy {
            await withCheckedContinuation { waiting.append($0) }
        } else {
            isBusy = true
        }
        let result = await operation()
        if waiting.isEmpty { isBusy = false } else { waiting.removeFirst().resume() }
        return result
    }
}

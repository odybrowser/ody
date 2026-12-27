import OdyIdentity

@MainActor
final class LeaveCheck {
    private(set) var windows: Set<WindowID>
    private var continuation: CheckedContinuation<Bool, Never>?

    init(_ windows: [WindowID]) {
        self.windows = Set(windows)
    }

    func answer(_ ask: @escaping @MainActor () async -> Bool) async -> Bool {
        await withCheckedContinuation { continuation in
            self.continuation = continuation
            Task { self.settle(await ask()) }
        }
    }

    func closed(_ window: WindowID) {
        guard windows.remove(window) != nil, windows.isEmpty else { return }
        settle(true)
    }

    private func settle(_ leaves: Bool) {
        continuation?.resume(returning: leaves)
        continuation = nil
    }
}

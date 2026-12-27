import AppKit

enum WorkspaceClient {
    @MainActor
    static func isApplicationRunning(_ bundleID: String) -> AsyncStream<Bool> {
        AsyncStream { continuation in
            let observation = NSWorkspace.shared.observe(\.runningApplications, options: .initial) { workspace, _ in
                continuation.yield(workspace.runningApplications.contains { $0.bundleIdentifier == bundleID })
            }
            continuation.onTermination = { _ in observation.invalidate() }
        }
    }
}

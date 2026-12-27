@MainActor
package protocol BlockListEngine {
    func setAdBlockExcludedHosts(_ hosts: [String])
    func setBlockLists(_ texts: [String]) async -> Bool
}

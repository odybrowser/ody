import ODK
import OdyApplication

struct EngineBlockLists: BlockListEngine {
    let engine: any BrowserApplication

    func setAdBlockExcludedHosts(_ hosts: [String]) { engine.setAdBlockExcludedHosts(hosts) }

    func setBlockLists(_ texts: [String]) async -> Bool { await engine.setBlockLists(texts) }
}

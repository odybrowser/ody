import Foundation
import ODK
import ODYCore
import Observation

/// A profile's preferences, kept current by OdyCore's reports as ADK's are by ArcCore's preferences observer.
@MainActor
@Observable
final class ChromiumPreferences: BrowserContextPreferences {
    private var directory: URL?
    private var asks = false
    private(set) var searchEngines: [SearchEngine] = []
    private(set) var defaultSearchEngine: SearchEngine?
    private var suggests = true
    @ObservationIgnored private let core: ODYPreferences?
    @ObservationIgnored private let delegate = PreferencesDelegate()

    init(core: ODYPreferences?) {
        self.core = core
        delegate.preferences = self
        core?.delegate = delegate
    }

    var downloadDirectory: URL? {
        get { directory }
        set { core?.downloadDirectory = newValue }
    }

    var asksWhereToSaveDownloads: Bool {
        get { asks }
        set { core?.asksWhereToSaveDownloads = newValue }
    }

    var includesSearchSuggestions: Bool {
        get { suggests }
        set { core?.searchSuggestEnabled = newValue }
    }

    func setDefaultSearchEngine(_ engine: SearchEngine) {
        core?.setDefaultSearchEngineWithKeyword(engine.keyword)
    }

    func addSearchEngine(_ engine: SearchEngine) {
        core?.addSearchEngine(
            withName: engine.name, keyword: engine.keyword, url: engine.url, faviconURL: engine.faviconURL)
    }

    fileprivate func changed(_ core: ODYPreferences) {
        if core.downloadDirectory != directory { directory = core.downloadDirectory }
        if core.asksWhereToSaveDownloads != asks { asks = core.asksWhereToSaveDownloads }
        if core.searchSuggestEnabled != suggests { suggests = core.searchSuggestEnabled }
        let engines = (core.searchEngines ?? []).map { SearchEngine($0) }
        if engines != searchEngines { searchEngines = engines }
        let current = core.defaultSearchEngine.map(SearchEngine.init)
        if current != defaultSearchEngine { defaultSearchEngine = current }
    }
}

@MainActor
private final class PreferencesDelegate: NSObject, ODYPreferencesDelegate {
    weak var preferences: ChromiumPreferences?

    func preferencesDidChange(_ preferences: ODYPreferences) { self.preferences?.changed(preferences) }
}

extension SearchEngine {
    @MainActor
    fileprivate init(_ core: ODYSearchEngine) {
        self.init(
            name: core.name, keyword: core.keyword, url: core.url, faviconURL: core.faviconURL,
            isPrepopulated: core.isPrepopulated, isActive: core.isActive)
    }
}

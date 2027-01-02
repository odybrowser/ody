import Foundation
import Observation

@MainActor
@Observable
package final class StorableHome {
    private struct Stored: Codable {
        var lastSelectedHomePage: LibrarySection
        var flyoutSources: [String]?
        var historySource: HistorySource?
    }

    @ObservationIgnored private let url: URL
    package var lastSelectedHomePage: LibrarySection {
        didSet { if oldValue != lastSelectedHomePage { save() } }
    }
    package var flyoutSources: Set<FlyoutSource> {
        didSet { if oldValue != flyoutSources { save() } }
    }

    package var historySource: HistorySource {
        didSet { if oldValue != historySource { save() } }
    }

    private func save() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let stored = Stored(
            lastSelectedHomePage: lastSelectedHomePage,
            flyoutSources: FlyoutSource.allCases.filter(flyoutSources.contains).map(\.rawValue),
            historySource: historySource)
        try? encoder.encode(stored).write(to: url, options: .atomic)
    }

    package init(directory: URL) {
        url = directory.appendingPathComponent("home.json")
        let stored = (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(Stored.self, from: $0) }
        lastSelectedHomePage = stored?.lastSelectedHomePage ?? .downloads
        historySource = stored?.historySource ?? .history
        flyoutSources =
            stored?.flyoutSources.map { Set($0.compactMap(FlyoutSource.init(rawValue:))) } ?? Set(FlyoutSource.allCases)
    }
}

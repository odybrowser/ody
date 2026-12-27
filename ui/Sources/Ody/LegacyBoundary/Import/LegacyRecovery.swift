import Foundation
import OdyApplication
import OdyPersistence

@MainActor
enum LegacyRecovery {
    static func points(in directory: URL, fallback: SidebarState) -> [RecoveryPoint] {
        let layout = StorageLayout(dataDirectory: directory)
        guard layout.storedGenerations().isEmpty else { return [] }
        let urls = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        let copies = urls.compactMap(SidebarBackup.init).sorted { $0.date > $1.date }
            .map { (url: $0.url, when: $0.date.formatted(date: .abbreviated, time: .standard)) }
        let current = (url: directory.appendingPathComponent("sidebar.json"), when: "Current sidebar")
        return ([current] + copies).compactMap { copy in
            guard let state = try? SidebarPersistence.sidebar(from: Data(contentsOf: copy.url)) else { return nil }
            let summary = RestoreContents.summary(tabs: state.tabCount, spaces: state.spaces.count)
            return RecoveryPoint(label: "\(copy.when) · \(summary)") {
                PendingImport.settle(layout)
                _ = try LegacyImporter(directory: directory, layout: layout, sidebar: copy.url).run(fallback: fallback)
            }
        }
    }
}

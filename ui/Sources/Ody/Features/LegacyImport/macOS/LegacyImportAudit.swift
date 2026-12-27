import Foundation
import OdyDomain
import OdyIdentity

struct LegacyImportAudit: Codable, Equatable {
    var sourceTabs = 0
    var sourceSplits = 0
    var sourceFolders = 0
    var sourceArchive = 0
    var retainedContents = 0
    var retainedSplits = 0
    var retainedFolders = 0
    var retainedArchive = 0
    var copiedTabs = 0
    var unresolved: [UUID] = []
    var mismatches: [String] = []
    var imbalances: [String] = []
    var storage: [String] = []

    var failures: [String] { mismatches + imbalances + storage }
}

extension LegacyImportAudit {
    init(state: LegacySidebar, records: [ContextRecords]) {
        let converted = LegacyRecordComparison(state: state, records: records)
        let legacyTabs = Set(state.tree.items.values.compactMap { $0.tab == nil ? nil : TabID($0.id) })
        for item in state.tree.items.values.sorted(by: { $0.id.uuidString < $1.id.uuidString }) {
            switch item.kind {
            case .tab(let tab):
                sourceTabs += 1
                let differences = converted.differences(of: tab, in: item)
                if differences == nil { unresolved.append(tab.id) } else { retainedContents += 1 }
                mismatches += differences ?? []
            case .splitView(let data):
                sourceSplits += 1
                guard let differences = converted.differences(of: data, in: item) else { continue }
                retainedSplits += 1
                mismatches += differences
            case .folder(let folder):
                sourceFolders += 1
                guard let differences = converted.differences(of: folder, in: item) else { continue }
                retainedFolders += 1
                mismatches += differences
            case .container:
                mismatches += converted.orderDifferences(under: item)
            }
        }
        sourceArchive = state.archive.count
        retainedArchive = state.archive.count { converted.archive.contains(ArchiveEntryID($0.id)) }
        let splits = Set(state.tree.items.values.compactMap { $0.tab == nil && $0.folder == nil ? TabID($0.id) : nil })
        copiedTabs = converted.tabs.keys.count { !legacyTabs.contains($0) && !splits.contains($0) }
    }
}

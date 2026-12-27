import Foundation
import Observation
import OdyDomain
import OdyIdentity

@MainActor
@Observable
package final class DepartingRows {
    private var held: [SpaceID: Set<TabID>] = [:]
    @ObservationIgnored private var releases: [SpaceID: Task<Void, Never>] = [:]
    @ObservationIgnored private let records: WindowRecords
    @ObservationIgnored private let state: WindowState

    package init(records: WindowRecords, state: WindowState) {
        self.records = records
        self.state = state
    }

    package func tabs(in space: SpaceID) -> Set<TabID> { held[space] ?? [] }

    package func schedule(leaving old: ContentID, goingTo new: ContentID, in space: SpaceID) {
        guard let leaving = records.tab(holding: old)?.id else { return }
        let collapsedOld = collapsed(above: old)
        guard !collapsedOld.isEmpty, !collapsedOld.subtracting(collapsed(above: new)).isEmpty else { return }
        held[space, default: []].insert(leaving)
        releases[space]?.cancel()
        releases[space] = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(100))
            guard !Task.isCancelled else { return }
            self?.held[space] = nil
            self?.releases[space] = nil
        }
    }

    private func collapsed(above content: ContentID) -> Set<FolderID> {
        guard let item = records.item(of: content) else { return [] }
        return Set(records.folderPath(of: item).filter { !state.isExpanded($0) })
    }
}

import Foundation
import OdyDomain
import OdyIdentity

extension TabTransfers {
    package func recover() -> [TransferResolution] {
        var moves: Set<MoveID> = []
        for store in stores.regularStores { moves.formUnion(store.records.transfers.keys) }
        let resolutions = moves.sorted { "\($0)" < "\($1)" }.map { recover($0) }
        settle()
        return resolutions
    }

    private func recover(_ id: MoveID) -> TransferResolution {
        var resolution = TransferResolution(move: id, actions: [])
        do {
            guard let (decision, _) = try? decision(id) else {
                try discardStage(id, into: &resolution)
                return resolution
            }
            if decision.phase == .decided {
                let known = try store(ContextID(profile: decision.peer, mode: .regular)).records.transfers[id]
                if known?.phase != .published {
                    try publish(id)
                    resolution.actions.append(.published)
                }
                try acknowledge(id)
                resolution.actions.append(.acknowledged)
            }
            if try store(ContextID(profile: decision.peer, mode: .regular)).records.transfers[id] != nil {
                try retire(id)
                resolution.actions.append(.retired)
            }
            try release(id)
            resolution.actions.append(.released)
        } catch {
            resolution.actions.append(.deferred)
        }
        return resolution
    }

    private func discardStage(_ id: MoveID, into resolution: inout TransferResolution) throws {
        for destination in stores.regularStores {
            guard let record = destination.records.transfers[id], record.role == .destination else { continue }
            _ = try store(ContextID(profile: record.peer, mode: .regular))
            try commit([.deleteTransfer(id)], to: destination)
            try save(destination.context)
            resolution.actions.append(record.phase == .staged ? .discardedStage : .retired)
        }
        plans[id] = nil
    }
}

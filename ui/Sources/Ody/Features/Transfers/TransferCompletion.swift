import Foundation
import OdyDomain
import OdyIdentity

extension TabTransfers {
    package var stranded: [MoveID] {
        Set(stores.regularStores.flatMap { $0.records.transfers.keys }).sorted { "\($0)" < "\($1)" }
    }

    package func finishLater() {
        guard completion == nil, !stranded.isEmpty else { return }
        completion = Task { [weak self] in
            var attempt = 0
            while self?.stranded.isEmpty == false {
                attempt += 1
                guard let delay = self?.dependencies.retryDelay(attempt) else { return }
                try? await Task.sleep(for: delay)
                guard !Task.isCancelled else { return }
                _ = self?.recover()
            }
            self?.completion = nil
        }
    }

    package func settled(_ moves: [MoveID]) async {
        guard !Set(moves).isDisjoint(with: stranded) else { return }
        await withCheckedContinuation { waiters.append((Set(moves), $0)) }
    }

    func settle() {
        let left = Set(stranded)
        let done = waiters.filter { $0.moves.isDisjoint(with: left) }
        waiters.removeAll { $0.moves.isDisjoint(with: left) }
        for waiter in done { waiter.continuation.resume() }
    }
}

import Foundation

@MainActor
package final class WriteQueue<Batch: DurableBatch> {
    private struct Entry {
        var batch: Batch
        var attempted = false
    }

    package var policy: WritePolicy
    package private(set) var durableRevision: Revision
    package private(set) var failure: WriteFailure?
    package private(set) var isFrozen = false
    package var acknowledged: (ClosedRange<Revision>) -> Void = { _ in }
    package var changed: () -> Void = {}
    private var pending: [Entry] = []
    private var heldSince: ContinuousClock.Instant?
    private var timer: Task<Void, Never>?
    private let write: (Batch) throws -> Void

    package init(
        durableRevision: Revision, policy: WritePolicy = WritePolicy(), write: @escaping (Batch) throws -> Void
    ) {
        self.durableRevision = durableRevision
        self.policy = policy
        self.write = write
    }

    package var isSaved: Bool { pending.isEmpty }
    package var isBlocked: Bool { pending.count >= policy.pendingLimit }

    package func enqueue(_ batch: Batch) {
        guard !isFrozen else { return }
        if batch.isCoalescable, let last = pending.last, last.batch.isCoalescable, !last.attempted {
            pending[pending.count - 1].batch = last.batch.merged(with: batch)
        } else {
            pending.append(Entry(batch: batch))
        }
        if failure == nil { schedule(after: batch.isCoalescable ? holdingDelay() : .zero) }
        changed()
    }

    @discardableResult
    package func flush() -> Bool {
        timer?.cancel()
        timer = nil
        drain()
        return pending.isEmpty
    }

    package func freeze() {
        timer?.cancel()
        timer = nil
        isFrozen = true
    }

    private func holdingDelay() -> Duration {
        let now = ContinuousClock.now
        let since = heldSince ?? now
        heldSince = since
        return min(policy.delay, max(since + policy.maximumWait - now, .zero))
    }

    private func schedule(after delay: Duration) {
        timer?.cancel()
        timer = Task { [weak self] in
            if delay > .zero { try? await Task.sleep(for: delay) }
            guard !Task.isCancelled else { return }
            self?.drain()
        }
    }

    private func drain() {
        guard !isFrozen else { return }
        heldSince = nil
        while let entry = pending.first {
            do {
                try write(entry.batch)
            } catch {
                fail(entry.batch, with: error)
                return
            }
            pending.removeFirst()
            durableRevision = entry.batch.revisions.upperBound
            failure = nil
            acknowledged(entry.batch.revisions)
        }
        changed()
    }

    private func fail(_ batch: Batch, with error: any Error) {
        pending[0].attempted = true
        let attempts = (failure?.revision == batch.revisions.upperBound ? failure?.attempts ?? 0 : 0) + 1
        failure = WriteFailure(revision: batch.revisions.upperBound, attempts: attempts, reason: "\(error)")
        schedule(after: policy.retryDelay(after: attempts))
        changed()
    }
}

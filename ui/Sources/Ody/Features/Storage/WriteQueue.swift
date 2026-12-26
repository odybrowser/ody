import Foundation

@MainActor
package final class WriteQueue<Batch: DurableBatch> {
    private struct Entry {
        var batch: Batch
        var attempted = false
    }

    package let name: String
    package var policy: WritePolicy
    package private(set) var durableRevision: Revision
    package private(set) var failure: WriteFailure?
    package private(set) var metrics = WriteMetrics()
    package private(set) var isFrozen = false
    package var acknowledged: (ClosedRange<Revision>) -> Void = { _ in }
    package var changed: () -> Void = {}
    private var pending: [Entry] = []
    private var heldSince: ContinuousClock.Instant?
    private var timer: Task<Void, Never>?
    private let write: (Batch) throws -> Void

    package init(
        name: String, durableRevision: Revision, policy: WritePolicy = WritePolicy(),
        write: @escaping (Batch) throws -> Void
    ) {
        self.name = name
        self.durableRevision = durableRevision
        self.policy = policy
        self.write = write
    }

    package var pendingCount: Int { pending.count }
    package var isSaved: Bool { pending.isEmpty }
    package var isBlocked: Bool { pending.count >= policy.pendingLimit }

    package var status: QueueStatus {
        QueueStatus(
            name: name, durableRevision: durableRevision, pending: pending.count, isBlocked: isBlocked,
            failure: failure, metrics: metrics)
    }

    package func enqueue(_ batch: Batch) {
        guard !isFrozen else {
            metrics.dropped += 1
            return
        }
        if batch.isCoalescable, let last = pending.last, last.batch.isCoalescable, !last.attempted {
            pending[pending.count - 1].batch = last.batch.merged(with: batch)
            metrics.coalesced += 1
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
            let started = ContinuousClock.now
            do {
                try write(entry.batch)
            } catch {
                fail(entry.batch, with: error)
                return
            }
            pending.removeFirst()
            durableRevision = entry.batch.revisions.upperBound
            failure = nil
            record(ContinuousClock.now - started)
            acknowledged(entry.batch.revisions)
        }
        changed()
    }

    private func fail(_ batch: Batch, with error: any Error) {
        pending[0].attempted = true
        metrics.failures += 1
        let attempts = (failure?.revision == batch.revisions.upperBound ? failure?.attempts ?? 0 : 0) + 1
        failure = WriteFailure(revision: batch.revisions.upperBound, attempts: attempts, reason: "\(error)")
        schedule(after: policy.retryDelay(after: attempts))
        changed()
    }

    private func record(_ elapsed: Duration) {
        let milliseconds =
            Double(elapsed.components.seconds) * 1000 + Double(elapsed.components.attoseconds) / 1e15
        metrics.writes += 1
        metrics.totalMilliseconds += milliseconds
        metrics.longestMilliseconds = max(metrics.longestMilliseconds, milliseconds)
    }
}

import Foundation
import ODK

struct StubLifecycle {
    struct Facts {
        var url: URL?
        var isShown = false
        var isPlaying = false
        var isCapturing = false
        var isLoading = false
        var isCrashed = false
    }

    private(set) var state = PageLifecycle.active
    private(set) var holdsVote = false

    mutating func discard(_ facts: Facts) -> LifecycleOutcome {
        guard state != .discarded else { return .refused([.discarded]) }
        if let outcome = refusal(facts) { return outcome }
        holdsVote = false
        state = .discarded
        return .done
    }

    mutating func vote(_ facts: Facts) -> LifecycleOutcome {
        guard state != .discarded else { return .refused([.discarded]) }
        if let outcome = refusal(facts) { return outcome }
        holdsVote = true
        state = .frozen
        return .done
    }

    mutating func release() {
        holdsVote = false
        if state == .frozen { state = .active }
    }

    mutating func shown() -> Bool {
        if state == .frozen { state = .active }
        return wake()
    }

    mutating func hidden() {
        if holdsVote, state == .active { state = .frozen }
    }

    mutating func wake() -> Bool {
        guard state == .discarded else { return false }
        state = .active
        return true
    }

    private func refusal(_ facts: Facts) -> LifecycleOutcome? {
        guard let host = facts.url?.host(), !facts.isCrashed else { return .unknown }
        if host.hasPrefix("unknown.") { return .unknown }
        var blocks: Set<LifecycleBlock> = []
        if facts.isShown { blocks.insert(.visible) }
        if facts.isPlaying { blocks.insert(.playback) }
        if facts.isCapturing { blocks.insert(.capture) }
        if facts.isLoading || host.hasPrefix("busy.") { blocks.insert(.pendingWork) }
        if host.hasPrefix("form.") { blocks.insert(.unsavedInput) }
        return blocks.isEmpty ? nil : .refused(blocks)
    }
}

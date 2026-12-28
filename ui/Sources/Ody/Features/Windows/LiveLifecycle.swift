package enum LiveLifecycle: Sendable {
    case active, frozen, discarded
}

package enum LifecycleHold: Hashable, Sendable {
    case presented, moving, closing, leaving, keptActive
    case visible, recentlyVisible, playback, capture, connection, unsavedInput, pendingWork, notifications
    case devTools, optedOut, unsupported, discarded, discardAttempted
}

package enum LifecycleAnswer: Equatable, Sendable {
    case done
    case refused(Set<LifecycleHold>)
    case unknown
    case failed

    package func names(_ hold: LifecycleHold) -> Bool {
        if case .refused(let holds) = self { holds.contains(hold) } else { false }
    }
}

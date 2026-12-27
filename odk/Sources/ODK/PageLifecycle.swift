public enum PageLifecycle: Sendable {
    case active
    case frozen
    case discarded
}

public enum LifecycleBlock: Int, Hashable, Sendable, CaseIterable {
    case visible, recentlyVisible, playback, capture, connection, unsavedInput, pendingWork, notifications, devTools
    case optedOut, unsupported, discarded, discardAttempted
}

public enum LifecycleOutcome: Equatable, Sendable {
    case done
    case refused(Set<LifecycleBlock>)
    case unknown
    case failed
}

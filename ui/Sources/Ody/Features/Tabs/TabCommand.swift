package enum TabCommand: Hashable, Sendable {
    case close, restoreLastClosed, selectNext, selectPrevious, selectLast
    case select(Int)
    case cycleRecent(forward: Bool)
    case togglePin, toggleFavorite, duplicate, reset, clearUnpinned, resetPinned, rename
}

package enum PaneCommand: Hashable, Sendable {
    case add, closeFocused, separateFocused, maximizeFocused, focusNext, focusPrevious
    case focus(Int)
}

package enum ExtensionCommand: Hashable, Sendable {
    case add, manage, openPicker
    case run(String)
}

package enum DeveloperCommand: Hashable, Sendable {
    case toggleTools, inspect, console, network, toggleDeveloperMode, taskManager, revealData, copyInfo
}

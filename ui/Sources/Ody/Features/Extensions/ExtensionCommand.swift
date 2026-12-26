package enum ExtensionCommand: Hashable, Sendable, Codable {
    case add, manage, openPicker
    case run(String)
}

package enum DeveloperCommand: Hashable, Sendable, Codable {
    case toggleTools, inspect, console, network, toggleDeveloperMode, taskManager, revealData, copyInfo
}

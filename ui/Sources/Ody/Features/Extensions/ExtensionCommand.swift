package enum ExtensionCommand: Hashable, Sendable, Codable {
    case add, manage, openPicker
    case run(String)
}

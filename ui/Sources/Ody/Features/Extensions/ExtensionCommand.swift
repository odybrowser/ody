package enum ExtensionCommand: Hashable, Sendable {
    case add, manage, openPicker
    case run(String)
}

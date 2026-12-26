import OdyDomain

@MainActor
final class WindowRuntime<Engine: LiveEngine> {
    let id: WindowID
    let kind: WindowKind
    weak var host: (any WindowHost<Engine>)?
    var owners: [ContextID: WindowContextController<Engine>] = [:]
    var isClosing = false
    var isAskingToLeave = false
    var heldAtClose: [ContentKey] = []

    init(id: WindowID, kind: WindowKind, host: any WindowHost<Engine>) {
        self.id = id
        self.kind = kind
        self.host = host
    }

    func owner(in context: ContextID) -> WindowContextController<Engine> {
        if let owner = owners[context] { return owner }
        let owner = WindowContextController<Engine>(window: id, context: context)
        owners[context] = owner
        return owner
    }

    func accepts(_ context: ContextID) -> Bool {
        !isClosing && kind.isPrivate == context.isPrivate
    }
}

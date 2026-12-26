package enum PeekDismissal: Equatable, Sendable {
    case close
    case confirm
    case ignore

    package enum ExitBinding: Equatable, Sendable { case unbound, low, overridesPage, promptsAfterPage }

    package init(consumedKeyDown: Bool, isEditingText: Bool, exit: ExitBinding, isFront: Bool, isAwaiting: Bool) {
        var prefersConfirmation = consumedKeyDown || isEditingText
        switch exit {
        case .unbound, .low: prefersConfirmation = true
        case .overridesPage: prefersConfirmation = false
        case .promptsAfterPage: break
        }
        guard isFront else {
            self = .ignore
            return
        }
        self = prefersConfirmation && !isAwaiting ? .confirm : .close
    }
}

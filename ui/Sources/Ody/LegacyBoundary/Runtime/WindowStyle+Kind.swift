import OdyApplication

extension WindowStyle {
    var kind: WindowKind {
        switch self {
        case .standard(.global): .regular
        case .standard(.standalone): .standalone
        case .standard(.incognito): .incognito
        case .little: .little
        }
    }
}

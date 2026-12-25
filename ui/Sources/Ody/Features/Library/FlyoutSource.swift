package enum FlyoutSource: String, CaseIterable, Sendable {
    case captures, downloads

    package var title: String {
        switch self {
        case .captures: "Captures"
        case .downloads: "Downloads"
        }
    }
}

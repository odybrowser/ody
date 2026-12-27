package struct Handoff: Equatable, Sendable, Codable {
    package enum Outcome: String, Sendable, Codable {
        case moved
        case refused
        case deferred
        case ineligible
    }

    package var content: Outcome
    package var peek: Outcome?

    var ensured: Ensured {
        switch content {
        case .moved: .moved
        case .refused: .refused
        case .deferred: .deferred
        case .ineligible: .unavailable
        }
    }
}

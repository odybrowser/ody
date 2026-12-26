import Foundation

package struct LinkRouter: Sendable {
    package var routing: StorableLinkRoutingState
    package var littleTakesExternalLinks: Bool

    package init(routing: StorableLinkRoutingState, littleTakesExternalLinks: Bool) {
        self.routing = routing
        self.littleTakesExternalLinks = littleTakesExternalLinks
    }

    package func opensExternalLinkInLittle(_ url: URL) -> Bool {
        let rule = routing.rule(for: url)
        if rule == nil, littleTakesExternalLinks { return true }
        if case .littleArc = rule?.destination ?? routing.defaultDestination { return true }
        return false
    }

    package func opensPageLinkInLittle(_ url: URL?) -> Bool {
        if case .littleArc = routing.rule(for: url)?.destination { true } else { false }
    }

    package func space(for url: URL?, recent: UUID, exists: (UUID) -> Bool) -> UUID {
        let destination = routing.rule(for: url)?.destination ?? routing.defaultDestination
        guard case .space(let id) = destination.target, exists(id) else { return recent }
        return id
    }

    package func otherSpace(for url: URL?, from space: UUID, exists: (UUID) -> Bool) -> UUID? {
        guard case .space(let id)? = routing.rule(for: url)?.destination.target, id != space, exists(id) else {
            return nil
        }
        return id
    }
}

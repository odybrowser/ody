import Foundation
import Observation

@MainActor
@Observable
package final class LinkRoutingClient {
    package private(set) var state: StorableLinkRoutingState
    @ObservationIgnored private let url: URL

    package init(directory: URL) {
        url = directory.appendingPathComponent("StorableLinkRouting.json")
        state =
            (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(StorableLinkRoutingState.self, from: $0) }
            ?? StorableLinkRoutingState()
    }

    package func updateState(_ state: StorableLinkRoutingState) {
        guard state != self.state else { return }
        self.state = state
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try? encoder.encode(state).write(to: url, options: .atomic)
    }
}

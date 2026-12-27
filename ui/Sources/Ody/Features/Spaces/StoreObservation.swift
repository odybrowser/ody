import Observation

@MainActor
@Observable
package final class StoreObservation {
    private var revision: UInt64 = 0

    package init() {}

    package func track() { _ = revision }

    package func changed() { revision &+= 1 }
}

import OdyIdentity

package struct ProfileScoped<Destination: Hashable, Value> {
    private var values: [ProfileID: [Destination: Value]] = [:]

    package init() {}

    package var count: Int { values.values.reduce(0) { $0 + $1.count } }

    package func value(for destination: Destination, in profile: ProfileID) -> Value? {
        values[profile]?[destination]
    }

    package mutating func value(
        for destination: Destination, in profile: ProfileID, make: () -> Value
    ) -> Value {
        if let existing = values[profile]?[destination] { return existing }
        let value = make()
        values[profile, default: [:]][destination] = value
        return value
    }

    package func all(in profile: ProfileID) -> [Value] { values[profile].map { Array($0.values) } ?? [] }

    package mutating func remove(_ profile: ProfileID) -> [Value] {
        values.removeValue(forKey: profile).map { Array($0.values) } ?? []
    }
}

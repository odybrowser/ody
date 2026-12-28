import OdyIdentity

package struct SignInFlows<Flow> {
    package struct Entry {
        package let owner: ObjectIdentifier
        package let profile: ProfileID
        package let flow: Flow
    }

    private var entries: [TabID: Entry] = [:]

    package init() {}

    package var count: Int { entries.count }
    package var tabs: [TabID] { Array(entries.keys) }

    package func tab(of owner: ObjectIdentifier) -> TabID? { entries.first { $0.value.owner == owner }?.key }

    package func flow(in tab: TabID) -> Flow? { entries[tab]?.flow }

    package mutating func begin(_ flow: Flow, in tab: TabID, for owner: ObjectIdentifier, profile: ProfileID) {
        entries[tab] = Entry(owner: owner, profile: profile, flow: flow)
    }

    package mutating func take(_ tab: TabID) -> Flow? { entries.removeValue(forKey: tab)?.flow }

    package mutating func prune(profileOf tab: (TabID) -> ProfileID?) -> [Flow] {
        let dropped = entries.filter { tab($0.key) != $0.value.profile }
        for key in dropped.keys { entries[key] = nil }
        return dropped.values.map(\.flow)
    }
}

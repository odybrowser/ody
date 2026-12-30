import Foundation
import ODK
import Observation
import OdyAdBlocker
import OdyAnalytics
import OdyApplication
import OdyLinkRouting
import OdyProfiles

struct SettingsClients {
    let profiles: any ProfileQueries
    let spaces: any SpaceRecords
    let keyBindings: KeyBindingsClient
    let adBlocker: AdBlocker
    let keptSites: KeptSites
    let linkRouting: LinkRoutingClient
    let analytics: AnalyticsClient
}

struct ProfileState: Identifiable, Equatable {
    let id: UUID
    let name: String
}

@MainActor
@Observable
final class PreferencesState {
    var currentProfileID = BrowserProfile.initialID
    var selectedKeyBindableActionIdentifier: String?
    var showsAirTrafficControl = false
    private(set) var profiles: [ProfileState] = []
    @ObservationIgnored private let queries: any ProfileQueries

    init(profiles: any ProfileQueries) {
        queries = profiles
    }

    var currentProfile: ProfileState? { profiles.first { $0.id == currentProfileID } ?? profiles.first }

    func reload() {
        profiles = queries.profiles.map { ProfileState(id: $0.id.rawValue, name: $0.name) }
    }
}

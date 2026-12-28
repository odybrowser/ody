import AppKit
import ODK

@MainActor
final class CommandBarProfileStates {
    private var states: [ObjectIdentifier: (context: any BrowserContext, state: CommandBarProfileState)] = [:]
    private var forgotten: Set<UUID> = []

    func state(for context: any BrowserContext) -> CommandBarProfileState {
        states[ObjectIdentifier(context)]?.state ?? CommandBarProfileState()
    }

    func forget(_ profile: UUID) {
        forgotten.insert(profile)
        states = states.filter { $0.value.context.id != profile }
    }

    func refresh(for context: any BrowserContext, update: @escaping (CommandBarProfileState) -> Void) {
        Task {
            var state = state(for: context)
            state.mostVisitedSites = await context.mostVisitedSites()
            state.siteEngagementScores = await context.siteEngagementScores().reduce(into: [:]) { hosts, origin in
                guard let host = origin.key.host() else { return }
                hosts[host] = max(hosts[host] ?? 0, origin.value)
            }
            let urls = Set(state.mostVisitedSites.map(\.url))
            state.favicons = state.favicons.filter { urls.contains($0.key) }
            publish(state)
            let missing = urls.filter { state.favicons[$0] == nil }
            for url in missing { state.favicons[url] = await context.favicon(forPageAt: url) }
            if !missing.isEmpty { publish(state) }
        }
        func publish(_ state: CommandBarProfileState) {
            guard !forgotten.contains(context.id) else { return }
            states[ObjectIdentifier(context)] = (context, state)
            update(state)
        }
    }
}

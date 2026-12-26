import AppKit
import ODK
import Observation
import OdyApplication

@MainActor
@Observable
final class CommandBarController: CommandHandling {
    private(set) var bar: CommandBar?
    @ObservationIgnored weak var host: (any CommandBarHost)?
    @ObservationIgnored let source: any CommandBarSource
    @ObservationIgnored private let picks: CommandBarPicks
    @ObservationIgnored private let profileStates: CommandBarProfileStates
    @ObservationIgnored private var opened: CommandBarSelection?
    @ObservationIgnored private var autocompletes: [UUID: any Autocomplete] = [:]

    init(source: any CommandBarSource, picks: CommandBarPicks, profileStates: CommandBarProfileStates) {
        self.source = source
        self.picks = picks
        self.profileStates = profileStates
    }

    func state(of command: CommandBarCommand) -> CommandState { .enabled }

    func perform(_ command: CommandBarCommand) { open(command == .newTab ? .newTab : .currentTab) }

    func open(_ destination: CommandBar.Destination, over anchor: CGRect? = nil) {
        guard let host, let opening = host.opening(destination) else { return }
        bar?.autocomplete.stop()
        let context = opening.context
        let bar = CommandBar(
            destination: opening.destination, anchor: anchor, autocomplete: autocomplete(for: context),
            currentURL: opening.currentURL, context: context, picks: picks, usesPicks: opening.usesPicks,
            commands: host.commands(), profile: profileStates.state(for: context), source: source)
        bar.perform = { [weak self, weak bar] action in
            if let self, let bar { self.perform(action, from: bar) }
        }
        self.bar = bar
        opened = host.selection
        refreshProfileState(of: bar, in: context)
    }

    func close() {
        end()
        host?.closeWindowHeldForBar()
    }

    func end() {
        guard let bar else { return }
        bar.autocomplete.stop()
        self.bar = nil
        host?.commandBarEnded()
    }

    func selectionChanged() {
        guard let bar, let opened, let host, opened != host.selection else { return }
        guard opened.content == nil, host.selection.content == nil, let context = host.shownContext else {
            return close()
        }
        self.opened = host.selection
        bar.changeSpace(
            to: context, autocomplete: autocomplete(for: context), commands: host.commands(),
            profile: profileStates.state(for: context))
        refreshProfileState(of: bar, in: context)
    }

    func forget(_ profile: UUID) { autocompletes[profile] = nil }

    private func perform(_ action: CommandBar.Action, from bar: CommandBar) {
        host?.perform(action, in: bar.destination, anchored: bar.anchor != nil) { end() }
    }

    private func refreshProfileState(of bar: CommandBar, in context: any BrowserContext) {
        profileStates.refresh(for: context) { [weak self, weak bar] state in
            guard let bar, self?.bar === bar, bar.contextID == context.id else { return }
            bar.update(state)
        }
    }

    private func autocomplete(for context: any BrowserContext) -> any Autocomplete {
        if let cached = autocompletes[context.id] { return cached }
        let autocomplete = context.makeAutocomplete()
        autocompletes[context.id] = autocomplete
        return autocomplete
    }
}

import AppKit
import ODK
import Observation
import OdyApplication
import OdyDomain

@MainActor
@Observable
final class CommandBar {
    let destination: Destination
    let anchor: CGRect?
    private(set) var autocomplete: any Autocomplete
    let currentURL: URL?
    private(set) var text = ""
    private(set) var scope: SearchEngine?
    private(set) var scopeColor: ScopeColor?
    @ObservationIgnored private var scopeColorTask: Task<Void, Never>?
    @ObservationIgnored private var textBeforeScope = ""
    private(set) var rows: [Row] = []
    private(set) var selectedKey: String?
    private(set) var edited = false
    private(set) var showsPrefill: Bool
    private(set) var suppressesInline = false
    private(set) var selection: NSRange
    private(set) var acceptedText: String?
    @ObservationIgnored private var lastSuggestedText: String?
    private(set) var context: any BrowserContext
    @ObservationIgnored private let picks: CommandBarPicks
    @ObservationIgnored private let usesPicks: Bool
    @ObservationIgnored private let source: any CommandBarSource
    private var profile: CommandBarProfileState
    @ObservationIgnored private var commands: [CommandAction]
    @ObservationIgnored private var startedFresh = false
    @ObservationIgnored private var tracker = QueryTracker<UInt>()
    @ObservationIgnored var perform: (Action) -> Void = { _ in }

    init(
        destination: Destination, anchor: CGRect? = nil, autocomplete: any Autocomplete, currentURL: URL?,
        context: any BrowserContext, picks: CommandBarPicks, usesPicks: Bool = true, commands: [CommandAction] = [],
        profile: CommandBarProfileState = CommandBarProfileState(), source: any CommandBarSource
    ) {
        self.destination = destination
        self.anchor = anchor
        self.autocomplete = autocomplete
        self.currentURL = currentURL
        self.context = context
        self.picks = picks
        self.usesPicks = usesPicks
        self.commands = commands
        self.profile = profile
        self.source = source
        showsPrefill = currentURL != nil
        selection = NSRange()
        rank()
    }

    var contextID: UUID { context.id }

    var query: CommandBarQuery { CommandBarQuery(text: text, keyword: scope?.keyword) }

    var answered: CommandBarQuery? {
        autocomplete.input.map { CommandBarQuery(text: $0.text, keyword: $0.keyword) }
    }

    var answersText: Bool { answered == query }

    func update(_ profile: CommandBarProfileState) {
        guard profile != self.profile else { return }
        self.profile = profile
        rank()
    }

    func favicon(forSiteAt url: URL) -> NSImage? { profile.favicons[url] }

    func changeSpace(
        to context: any BrowserContext, autocomplete: any Autocomplete, commands: [CommandAction],
        profile: CommandBarProfileState
    ) {
        self.commands = commands
        self.profile = profile
        tracker.edited()
        guard self.context.id != context.id else { return rank() }
        self.autocomplete.stop()
        self.context = context
        self.autocomplete = autocomplete
        startedFresh = false
        tracker.restart()
        if let scope {
            self.scope = context.preferences.activeSearchEngines.first { $0.keyword == scope.keyword }
            scopeColorTask?.cancel()
            scopeColor = nil
            if let engine = self.scope { loadScopeColor(for: engine) }
        }
        replaceText(text, caret: min(selection.location, text.utf16.count))
    }

    var selectedIndex: Int {
        selectedKey.flatMap { key in rows.firstIndex { $0.id == key } } ?? 0
    }

    func select(_ index: Int) {
        selectedKey = index > 0 && rows.indices.contains(index) ? rows[index].id : nil
        acceptedText = nil
        lastSuggestedText = suggestedField.string
    }

    func moveSelection(_ offset: Int) {
        guard !rows.isEmpty else { return }
        select(min(max(selectedIndex + offset, 0), rows.count - 1))
    }

    func edit(_ text: String, selection: NSRange, deleting: Bool, composing: Bool = false) {
        edited = true
        showsPrefill = false
        selectedKey = nil
        acceptedText = nil
        self.selection = selection
        suppressesInline = deleting || composing || selection.location < (text as NSString).length
        guard text != self.text else { return }
        self.text = text
        tracker.edited()
        if text.isEmpty { autocomplete.stop() } else { start(preventsInlineAutocomplete: suppressesInline) }
        rank()
    }

    func selectText(_ selection: NSRange, in string: String) {
        edited = true
        self.selection = selection
        acceptedText = string
    }

    var siteSearchHint: SearchEngine? {
        guard scope == nil, !text.isEmpty else { return nil }
        let typed = text.lowercased()
        return context.preferences.activeSearchEngines.filter { $0.keyword.lowercased().hasPrefix(typed) }
            .min { $0.keyword.count < $1.keyword.count }
    }

    func pressTab() {
        if scope != nil {
            if text.isEmpty { leaveScope(text: "", caret: 0) }
        } else if let engine = siteSearchHint {
            enterScope(engine)
        }
    }

    func enterScope(_ engine: SearchEngine) {
        textBeforeScope = text
        scope = engine
        loadScopeColor(for: engine)
        replaceText("", caret: 0)
    }

    private func loadScopeColor(for engine: SearchEngine) {
        scopeColorTask?.cancel()
        scopeColor = engine.autoActivatedColor.map { ScopeColor(color: .siteSearch($0), isFromTable: true) }
        guard scopeColor == nil, let host = engine.emptySearchURL?.host() else { return }
        scopeColorTask = Task { [weak self, context] in
            guard let color = await context.siteSearchDominantColor(host: host), !Task.isCancelled else { return }
            self?.scopeColor = ScopeColor(color: color, isFromTable: false)
        }
    }

    func leaveScopeBackward() {
        let before = textBeforeScope
        leaveScope(text: before + text, caret: before.utf16.count)
    }

    func cancelScope() -> Bool {
        guard scope != nil else { return false }
        leaveScope(text: "", caret: 0)
        return true
    }

    private func leaveScope(text: String, caret: Int) {
        scope = nil
        scopeColorTask?.cancel()
        scopeColor = nil
        replaceText(text, caret: caret)
    }

    private func replaceText(_ text: String, caret: Int) {
        edited = true
        showsPrefill = false
        selectedKey = nil
        acceptedText = nil
        suppressesInline = true
        selection = NSRange(location: caret, length: 0)
        self.text = text
        tracker.edited()
        if text.isEmpty { autocomplete.stop() } else { start(preventsInlineAutocomplete: true) }
        rank()
    }

    func deleteSelectedRow() {
        guard rows.indices.contains(selectedIndex), case .match(let match) = rows[selectedIndex].source else { return }
        if match.kind == .searchHistory, match.isDeletable { autocomplete.delete(match) }
    }

    func submit(_ modifiers: NSEvent.ModifierFlags) {
        if let held = tracker.submit(modifiers.rawValue, answered: answered, for: query) {
            act(NSEvent.ModifierFlags(rawValue: held))
        }
    }

    func answersArrived() {
        rank()
        if let held = tracker.arrived(answered, for: query) { act(NSEvent.ModifierFlags(rawValue: held)) }
    }

    private func act(_ modifiers: NSEvent.ModifierFlags) {
        guard rows.indices.contains(selectedIndex) else { return }
        let row = rows[selectedIndex]
        if !text.isEmpty, usesPicks { picks.record(row.id, for: text, in: context.id) }
        switch row.source {
        case .tab(let tab): perform(.switchTo(tab.content))
        case .command(let command):
            if usesPicks { picks.recordCommand(command.id, in: context.id) }
            perform(.runCommand(command))
        case .match, .page:
            guard let url = row.url else { return }
            if modifiers.contains(.option), destination == .newTab {
                perform(.openInSplitView(url))
            } else {
                perform(.open(url, background: modifiers.contains(.command)))
            }
        }
    }

    private func rank() {
        let ranked = text.isEmpty ? emptyRows : typedRows
        if ranked != rows { rows = ranked }
        let output = suggestedField.string
        guard output != lastSuggestedText else { return }
        lastSuggestedText = output
        if let acceptedText, !suppressesInline,
            NSMaxRange(clamped(selection, to: acceptedText)) == (acceptedText as NSString).length
        {
            self.acceptedText = nil
        }
    }

    private var emptyRows: [Row] {
        guard scope == nil else { return [] }
        return CommandBarRows.empty(
            current: destination == .currentTab ? source.currentPage : nil, tabs: source.tabs,
            sites: profile.mostVisitedSites, switchesToTabs: destination == .newTab)
    }

    private var typedRows: [Row] {
        let shows = tracker.shows(answered, for: query)
        func kept(_ matches: [AutocompleteMatch]) -> [AutocompleteMatch] {
            guard shows else { return [] }
            return scope == nil ? matches : matches.filter { [.searchOtherEngine, .searchHistory].contains($0.kind) }
        }
        return CommandBarRows.ranked(
            query: text, matches: kept(autocomplete.matches), additionalMatches: kept(autocomplete.additionalMatches),
            tabs: destination == .newTab && scope == nil ? source.tabs : [], commands: scope == nil ? commands : [],
            commandUsage: usesPicks ? picks.commandUsage(in: context.id) : [:], profile: profile,
            lastPick: usesPicks ? picks.pick(for: text, in: context.id) : nil, now: .now)
    }

    private func start(preventsInlineAutocomplete: Bool) {
        autocomplete.start(
            AutocompleteInput(
                text: text, cursorPosition: min(selection.location, text.utf16.count),
                preventsInlineAutocomplete: preventsInlineAutocomplete, startsFresh: !startedFresh,
                keyword: scope?.keyword, currentURL: destination == .currentTab ? currentURL : nil))
        startedFresh = true
    }
}

extension BrowserContext {
    fileprivate func siteSearchDominantColor(host: String) async -> NSColor? {
        guard let entry = await history(matching: host, maxResults: 1).first,
            let icon = await favicon(forPageAt: entry.url)
        else { return nil }
        return DominantColor.color(of: icon)?.darkened(byLightness: 0.15)
    }
}

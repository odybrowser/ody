import AppKit
import ODK
import OdyAnalytics
import OdyApplication
import OdyDomain
import OdyIdentity

extension WindowScope {
    func wire() {
        wireSelection()
        wirePages()
        wireSidebar()
        wireOwners()
        closed.shownSpace = { [selection] in selection.shownSpace }
        archive.shownSpace = { [selection] in selection.shownSpace }
        archive.start()
        features.focus.page = { [pages] id in pages.all.first { $0.id == id.rawValue } }
        features.focus.arbiter.surface = { [weak self] in
            self?.focusSurface ?? FocusSurface(isOpen: false, blockers: [], target: nil, generation: 0)
        }
        loadExtensions()
    }

    private func wireSelection() {
        selection.isSuspended = { [weak self] in self?.features.spaces.creation != nil }
        selection.changed = { [weak self] change in self?.selectionChanged(change) }
        state.saved = { [app] in app.scheduleCapture() }
        picks.outline = { [weak self] in self?.sidebarQueries.outline(of: $0) }
        picks.select = { [weak self] in self?.switching.select($0, keepingPicks: true) }
        library.changed = { [weak self] section in
            guard let self else { return }
            if section != .archive { peeks.closeArchived() }
            libraryModel.sectionChanged(to: section)
        }
    }

    private func wirePages() {
        pages.changed = { [weak self] in self?.presentationChanged(.runtime) }
        pages.installed = { [weak self] page, content in self?.saving.installed(page, for: content) }
        pages.forgot = { [weak self] content in
            self?.features.navigation.waiting.forget(content)
            self?.saving.forget(content)
        }
        pages.openedBrowser = { [weak self] context in
            guard let self else { return }
            app.storage.sessions.register(id, in: context)
        }
        pages.peers = { [app] in app.windows.all.map(\.pages) }
        saving.focused = { [weak self] in self?.switching.select($0, keepingPicks: true) }
        saving.settlesSignIn = { [weak self] content, url in
            self?.features.previews.signInPageSettled(content.rawValue, at: url) ?? false
        }
        let earlier = presentation.changed
        presentation.changed = { [waiting = features.navigation.waiting] change in
            earlier(change)
            waiting.presentationChanged(change)
        }
    }

    private func wireSidebar() {
        sidebarQueries.membership = { [selection] in selection.membership }
        sidebarQueries.departing = { [departing] in departing.tabs(in: $0) }
        sidebarMoves.shownSpace = { [selection] in selection.shownSpace }
        sidebarMoves.shownTab = { [weak self] in self?.selection.current.flatMap { self?.records.tab(holding: $0)?.id }
        }
        sidebarMoves.show = { [switching] in switching.reveal($0) }
        sidebarMoves.awaitPane = { [splits] pane in splits.addPane(at: pane.index, orientation: pane.orientation) }
        rows.install()
    }

    private func wireOwners() {
        let toast: (ToastMessage, Toast.Location) -> Void = { [features] in features.toasts.present($0, at: $1) }
        let exitLibrary: () -> Void = { [library] in library.exit() }
        let window: () -> NSWindow? = { [weak self] in self?.window }
        let announce: (ContentID, PageID?) -> Void = { [weak self] in self?.announceBackground($0, from: $1) }
        let openBar: () -> Void = { [features] in features.commandBar.open(.newTab) }
        let note: (UsageSignal) -> Void = { [weak self] in self?.usage.note($0) }
        features.commands.performing = { [weak self] command, run in
            guard let self else { return run() }
            usage.performing(command.usage, run)
        }
        features.siteSettings.noted = note
        splits.joined = { note(.feature(.splitView)) }
        peeks.presented = { note(.feature(.peek)) }
        events.noted = note
        switching.leaveLibrary = exitLibrary
        switching.cancelSpaceCreation = { [features] in features.spaces.cancelCreation() }
        switching.bringToFront = { [weak self] in self?.bringToFront() }
        switching.openNewTabBar = openBar
        switching.focused = { [presentation] tab in presentation.focusedContent(of: tab.id) }
        opening.announce = announce
        opening.leaveLibrary = exitLibrary
        opening.focus = { [features] page in features.focus.request(.navigation, page: page) }
        closing.toast = { [features] in features.toasts.present($0, at: .window) }
        closing.closeWindow = { [weak self] in self?.closeUnasked() }
        closing.cancelsSignIn = { [app] content in
            app.windows.all.contains { $0.features.previews.cancelCalendarSignIn(in: content.rawValue) }
        }
        closing.reopenPeek = { [weak self] in self?.peeks.reopen($0) ?? false }
        closing.holdsPeek = { [weak self] entry in
            self?.peeks.reopenable.contains { $0.entry == entry } ?? false
        }
        closing.ended = { [weak self] in self?.contentEnded($0) }
        closing.unhide = { [app] link, folder in _ = app.liveFolders.unhide(link, in: folder) }
        closing.isLeaving = { [app] in app.storage.transfers.reserves($0) }
        closing.forgetCreation = { [app] content in
            for peer in app.windows.all { peer.state.forgetCreation(of: content) }
        }
        peeks.window = window
        peeks.noted = { [features] in features.commandBar.selectionChanged() }
        peeks.remembered = { [closing] in closing.note(.peek($0)) }
        peeks.returned = { [features] page in features.focus.request(.peekReturn, page: page) }
        peeks.ended = { [app] page in app.features.requests.pageEnded(PageID(page)) }
        front.covers = { [features] in
            features.shownDialog != nil || features.shownExtensionRequest != nil || features.commandBar.bar != nil
        }
        policy.peeksOnShiftClick = { [app] in app.features.peekLinks.onShiftClick }
        policy.openRouted = { [opening] url, space, background, opener in
            opening.openRouted(url, in: space, background: background, from: opener)
        }
        splits.openNewTabBar = openBar
        placement.peeksFromKeptTabs = { [app] in app.features.peekLinks.fromPinnedTabs }
        placement.toast = toast
        placement.announce = announce
        events.window = window
        events.show = { [weak self] in self?.showPage($0) }
        pageActions.toast = toast
        pageActions.closePeek = { [peeks] content in peeks.drop(over: [content]) }
        folders.toast = toast
        folders.window = window
        folders.leaveLibrary = exitLibrary
        folders.refresh = { [app] folder, manual in app.liveFolders.refresh(folder, manual: manual) }
        folders.setFeed = { [app] folder, address in app.liveFolders.setFeedAddress(address, in: folder) }
        moves.toast = toast
        moves.endToast = { [features] in features.toasts.dismiss($0) }
        moves.window = window
        moves.closeWindow = { [weak self] in self?.closeUnasked() }
        links.toast = toast
        others.own = { [weak self] in self }
    }
}

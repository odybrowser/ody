import AppKit
import ODK
import OdyApplication
import OdyDomain
import OdyIdentity
import OdySwitcher

extension WindowScope {
    var theme: WindowTheme { features.spaces.theme(of: selection.shownSpace) }

    var shownProfile: ProfileID? { little?.profile ?? records.profile(of: selection.shownSpace) }

    var profile: ProfileID? { front.context?.profile ?? shownProfile }

    var focusSurface: FocusSurface {
        var blockers: Set<FocusBlocker> = []
        if features.commandBar.bar != nil { blockers.insert(.commandBar) }
        if features.shownDialog != nil { blockers.insert(.dialog) }
        if features.shownExtensionRequest != nil { blockers.insert(.extensionRequest) }
        if showsSidebarPreview() { blockers.insert(.sidebarPreview) }
        return FocusSurface(
            isOpen: !app.runtime.isClosing(id), blockers: blockers, target: front.page.map { PageID($0.id) },
            generation: presentation.generation)
    }

    func selectionChanged(_ change: WindowSelection.Change) {
        switch change {
        case .space(let previous):
            app.liveFolders.refresh(in: selection.shownSpace)
            features.spaces.dismissStyleEditor()
            features.commandBar.selectionChanged()
            loadExtensions()
            if records.profile(of: previous) != records.profile(of: selection.shownSpace) {
                features.extensions.shownProfileChanged()
            }
            presentationChanged(.space)
            features.switcher.dismiss()
            noteFocusedSpace()
        case .content:
            if let little, !little.isPresented, selection.current != nil { little.isPresented = true }
            for content in selection.chosen.values { presentation.remember(content) }
            features.commandBar.selectionChanged()
            presentationChanged()
            app.scheduleCapture()
        }
    }

    func presentationChanged(_ reason: PresentationChange.Reason = .selection) {
        presentation.show(selection.current, reason: reason)
        toolbars.presentationChanged(pages.presented)
    }

    func loadExtensions() {
        if let profile = shownProfile { _ = app.engine.browserContext(id: profile.rawValue).extensions.items }
    }

    func noteFocusedSpace() {
        if kind == .regular, window?.isKeyWindow == true { app.lastSpace = selection.shownSpace }
    }

    func announceBackground(_ content: ContentID, from page: PageID?) {
        let home = records.space(of: content).flatMap { $0 == selection.shownSpace ? nil : $0 }
        guard chrome.mode == .noChrome || home != nil else { return }
        let location: Toast.Location =
            if let page, page.rawValue != pages.shown?.id || presentation.slots.count > 1 {
                .windowContent(page.rawValue)
            } else {
                .contentCard
            }
        features.toasts.present(
            .backgroundTabCreated(content.rawValue, space: home.flatMap { records.space($0)?.name }), at: location)
    }

    func contentEnded(_ content: ContentID) {
        peeks.drop(over: [content])
        pages.placeholders[content] = nil
    }

    func showPage(_ page: UUID) {
        if let anchor = pages.anchor(of: page) {
            if anchor != peeks.archived { switching.reveal(ContentID(anchor.rawValue)) } else { bringToFront() }
        } else if let content = pages.content(showing: page) {
            switching.reveal(content)
        }
    }

    func revealSelectedRow() {
        guard let item = selection.current.flatMap(records.item(of:)) else { return }
        state.expandAncestors(of: item)
        state.reveal()
    }

    func renameSelectedRow() {
        guard let item = selection.current.flatMap(records.item(of:)) else { return }
        revealSelectedRow()
        state.renaming = item
    }

    func reconcile() {
        features.previews.reconcile { [records] in records.profile(of: ContentID($0))?.rawValue }
        if records.space(selection.shownSpace) == nil || !records.spaces.contains(selection.shownSpace),
            let first = records.spaces.first
        {
            selection.show(first)
        }
        selection.forget { [records] in records.content($0) != nil }
        for content in Array(pages.contents.keys) where records.content(content) == nil {
            pages.release(content)?.drop()
        }
        peeks.reconcile()
        for content in Array(pages.placeholders.keys) where records.content(content) == nil {
            pages.placeholders[content] = nil
        }
        state.prune(
            folders: { [records] in records.folder($0) != nil }, contents: { [records] in records.content($0) != nil })
        presentation.forget(
            where: { [records] in records.tab($0) != nil }, contents: { [records] in records.content($0) != nil })
        if state.renaming != selection.current.flatMap(records.item(of:)) { state.renaming = nil }
        presentationChanged(.records)
    }
}

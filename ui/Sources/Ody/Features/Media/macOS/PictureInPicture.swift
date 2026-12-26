import AppKit
import ODK
import OdyApplication
import OdyDomain

@MainActor
protocol MediaHost: AnyObject {
    func page(_ id: UUID) -> (any Page)?
    func presentedPages(in window: NSWindow?) -> [any Page]
    func isPresented(_ page: UUID) -> Bool
    func isPrivate(_ page: UUID) -> Bool
    func blocksAutomaticPictureInPicture(_ page: UUID) -> Bool
    func toggleMuted(_ page: UUID)
    func showTab(of page: UUID)
}

@MainActor
@Observable
final class PictureInPicture {
    struct MediaControl {
        let page: any Page
        let type: MediaControlsType
    }

    private struct Session {
        var state: PictureInPictureState
        var controller: PictureInPictureController?
        var videoSize: CGSize?
        var playbackState: PictureInPicturePlaybackState?
        var showsPlaybackControls = false
    }

    @ObservationIgnored weak var host: (any MediaHost)?
    @ObservationIgnored private let targeting = MediaTargeting()
    private var sessions: [UUID: Session] = [:]
    private var tray = MediaTray()
    @ObservationIgnored private var shownPageID: UUID?
    @ObservationIgnored private var player: ObservablePlayer?
    @ObservationIgnored private var changedPages: [any Page] = []
    @ObservationIgnored private lazy var window = PictureInPictureWindow(
        onBackToTab: { [weak self] in self?.backToTab() }, onMinimize: { [weak self] in self?.minimize() },
        onClose: { [weak self] in self?.close() })

    init() {
        let center = NotificationCenter.default
        for name in [NSApplication.didHideNotification, NSApplication.didUnhideNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.visibilityChanged(of: nil) }
            }
        }
        for name in [NSWindow.didMiniaturizeNotification, NSWindow.didDeminiaturizeNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] notification in
                let window = notification.object as? NSWindow
                MainActor.assumeIsolated { if let window { self?.visibilityChanged(of: window) } }
            }
        }
    }

    var state: [UUID: PictureInPictureState] { sessions.mapValues(\.state) }
    var shownPage: UUID? { shownPageID }
    var trayPages: [UUID] { tray.entries.map(\.page.rawValue) }

    private func visibilityChanged(of window: NSWindow?) {
        host?.presentedPages(in: window).forEach(presentationChanged)
    }

    func presentationChanged(of page: any Page) {
        let isScheduled = !changedPages.isEmpty
        if !changedPages.contains(where: { $0.id == page.id }) { changedPages.append(page) }
        guard !isScheduled else { return }
        Task {
            let pages = changedPages
            changedPages = []
            var requested = false
            for page in pages { requested = update(page, requesting: !requested) || requested }
        }
    }

    func handle(_ event: PictureInPictureEvent, for pageID: UUID) {
        switch event {
        case .created(let controller):
            sessions[pageID, default: Session(state: .pendingActive)].controller = controller
        case .resolutionChanged(let size):
            sessions[pageID]?.videoSize = size
            if shownPageID == pageID { window.videoSize = size }
        case .show:
            guard let session = sessions[pageID], let controller = session.controller else { return }
            if session.state == .pendingHidden, let page = host?.page(pageID) {
                return exit(page, pausing: false, to: .pendingHidden)
            }
            guard let page = host?.page(pageID) else { return }
            sessions[pageID]?.state = .active
            let attributes = page.url.map(targeting.configuration.customAttributes) ?? []
            let player =
                (shownPageID == pageID ? player : nil)
                ?? ObservablePlayer(
                    session: page.mediaSession, playbackState: session.playbackState,
                    showPlaybackControls: session.showsPlaybackControls, attributes: attributes)
            self.player = player
            shownPageID = pageID
            window.show(
                controller.view, videoSize: session.videoSize, player: player,
                closeEnabled: !attributes.contains(.disableCloseButton))
        case .hide:
            let closedByUser = sessions[pageID]?.state == .userRequestedClose
            sessions[pageID]?.state = closedByUser ? .userClosed : .hidden
            dismiss(pageID)
        case .close:
            sessions[pageID]?.state = .removed
            dismiss(pageID)
        case .destroyed:
            sessions[pageID] = nil
            dismiss(pageID)
        case .playbackStateChanged(let state):
            sessions[pageID]?.playbackState = state
            if shownPageID == pageID { player?.playbackStateChanged(state) }
        case .playPauseVisibilityChanged(let visible):
            sessions[pageID]?.showsPlaybackControls = visible
            if shownPageID == pageID { player?.showPlaybackControls = visible }
        }
    }

    private func update(_ page: any Page, requesting: Bool) -> Bool {
        guard let host, host.page(page.id) != nil else { return false }
        let isPresented = host.isPresented(page.id)
        guard tray.presentationChanged(of: PageID(page.id), isPresented: isPresented) else { return false }
        let facts = page.mediaFacts
        var requested = false
        if targeting.canAutoManage(
            page.url, globallyDisabled: AutomaticPictureInPicture.isDisabled,
            siteBlocks: host.blocksAutomaticPictureInPicture(page.id))
        {
            let isActive = sessions[page.id]?.state.isActive ?? false
            switch targeting.effect(facts, isPresented: isPresented, isActive: isActive, requesting: requesting) {
            case .request: requested = requestPictureInPicture(for: page)
            case .exit: exit(page, pausing: false, to: .pendingHidden)
            case .requestInaudible:
                if page.mediaSession.requestPictureInPictureForMutedVideo() {
                    sessions[page.id, default: Session(state: .pendingActive)].state = .pendingActive
                    requested = true
                }
            case .none: break
            }
        }
        tray.set(
            targeting.mediaControls(
                facts, isPresented: isPresented, recordingTray: MediaControlsFlags.mediaTrayForRecordingTabsEnabled),
            for: PageID(page.id))
        return requested
    }

    @discardableResult
    private func requestPictureInPicture(for page: any Page) -> Bool {
        let requested = page.mediaSession.requestPictureInPicture()
        sessions[page.id, default: Session(state: .pendingActive)].state = requested ? .pendingActive : .requestFailed
        return requested
    }

    func visibleMediaControls(inPrivateWindow: Bool) -> [MediaControl] {
        guard let host else { return [] }
        return tray.visible(inPrivateWindow: inPrivateWindow) {
            host.isPrivate($0.rawValue)
        } state: {
            sessions[$0.rawValue]?.state
        }
        .compactMap { entry in host.page(entry.page.rawValue).map { MediaControl(page: $0, type: entry.type) } }
    }

    func canOpenPictureInPicture(for page: any Page) -> Bool { targeting.canOpenPictureInPicture(page.mediaFacts) }

    func openPictureInPicture(for page: any Page) {
        guard !(sessions[page.id]?.state.isActive ?? false) else { return }
        requestPictureInPicture(for: page)
    }

    func closeMediaControls(for pageID: UUID) { tray.close(PageID(pageID)) }

    func pageClosed(_ pageID: UUID) {
        tray.forget(PageID(pageID))
        sessions[pageID] = nil
    }

    func toggleMuted(_ pageID: UUID) { host?.toggleMuted(pageID) }

    func showTab(of pageID: UUID) {
        host?.showTab(of: pageID)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func backToTab() {
        guard let pageID = shownPageID else { return }
        guard let page = host?.page(pageID) else { return dismiss(pageID) }
        showTab(of: pageID)
        exit(page, pausing: false, to: .pendingHidden)
    }

    private func minimize() {
        guard let pageID = shownPageID else { return }
        guard let page = host?.page(pageID) else { return dismiss(pageID) }
        exit(page, pausing: false, to: .userRequestedMinimize)
    }

    private func close() {
        guard let pageID = shownPageID else { return }
        guard let page = host?.page(pageID) else { return dismiss(pageID) }
        exit(page, pausing: true, to: .userRequestedClose)
    }

    func perform(_ action: PictureInPictureAction) {
        switch action {
        case .backToTab: backToTab()
        case .minimize: minimize()
        case .close: close()
        }
    }

    private func exit(_ page: any Page, pausing: Bool, to state: PictureInPictureState) {
        let isEntering = sessions[page.id]?.state == .pendingActive
        sessions[page.id]?.state = state
        if !page.mediaSession.exitPictureInPicture(pausing: pausing), !isEntering {
            sessions[page.id]?.state = .closeFailed
            dismiss(page.id)
        }
    }

    private func dismiss(_ pageID: UUID) {
        guard shownPageID == pageID else { return }
        shownPageID = nil
        player = nil
        window.dismiss()
    }
}

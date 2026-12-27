import AppKit
import Observation
import OdyApplication
import OdyDomain
import SwiftUI

@MainActor
@Observable
final class WindowLayoutController: NSViewController {
    enum Hold { case menu, drag, windowDrag, popover, rename, sidebarPreview }

    static let floatingInset: CGFloat = 5
    private static let homeWidth: CGFloat = 417
    private static let homeSpring = (response: 0.205, damping: 1.0)
    private static let spaceCreationCloseSpring = (response: 0.175, damping: 1.0)
    static let lockAnimation = Animation.easeInOut(duration: 0.18)
    private static let hoverAnimation = Animation.spring(response: 0.17, dampingFraction: 0.8)

    @ObservationIgnored private let model: any WindowLayoutHost
    @ObservationIgnored private let content: (WindowLayoutController) -> AnyView
    private(set) var size = CGSize.zero
    private(set) var sidebarPresentation: SidebarPresentation
    private var resizingWidth: CGFloat?
    private var isPreviewingGestureHiddenSidebar = false
    @ObservationIgnored private var resize: SidebarResizeState?
    @ObservationIgnored private let pager = PageSwipeController<WindowLayoutPage>()
    @ObservationIgnored let peekSwipe = PeekDismissSwipe()
    private var pagerPosition = homeWidth
    private(set) var isPaging = false
    private(set) var holdsHover = false
    @ObservationIgnored private var hoverRelease: Task<Void, Never>?
    private var leadingSpace = 0
    private var restingSpaceID: UUID?
    private var homeOrder: [UUID]?
    private(set) var spaceCreationPull: (progress: CGFloat, reveal: CGFloat) = (0, 0)
    @ObservationIgnored private var pullTarget: CGFloat = 0
    @ObservationIgnored private var pullVelocity: CGFloat = 0
    @ObservationIgnored private var pullTick: CFTimeInterval?
    @ObservationIgnored private let pullTicker = DisplayLinkTicker()
    @ObservationIgnored private var pullArmedAt: CFTimeInterval?
    @ObservationIgnored private var pullAllowed: Bool?
    private var runningFade: SpaceCreationFade?
    @ObservationIgnored private let fadeTicker = DisplayLinkTicker()
    @ObservationIgnored private var fadeStart: CFTimeInterval = 0
    @ObservationIgnored private var laidOutSpaceCreation: SpaceCreation?
    @ObservationIgnored private var pendingSpaceSelection: UUID?
    @ObservationIgnored var spacesPageScroll: CGFloat = 0
    var iconPickerSpaceID: UUID?
    @ObservationIgnored private let hover = WindowHoverTracker()
    @ObservationIgnored let toolTipController = OdyToolTipController()
    @ObservationIgnored private var holds: Set<Hold> = []
    @ObservationIgnored private var revealingCurrentTab: Task<Void, Never>?
    @ObservationIgnored private var spaceStyleEditorPopover: (spaceID: UUID, popover: SpaceStyleEditorPopover)?
    private(set) var sidebarPreview: (id: UUID, anchor: CGRect)?
    @ObservationIgnored var sidebarPreviewFrame = CGRect.zero
    @ObservationIgnored private var trackingSidebarPreviewMenu = false
    @ObservationIgnored private var sidebarPreviewExit: Task<Void, Never>?
    @ObservationIgnored private var monitor: Any?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var appAppearance: NSKeyValueObservation?

    init(host: any WindowLayoutHost, content: @escaping (WindowLayoutController) -> AnyView) {
        model = host
        self.content = content
        sidebarPresentation = model.sidebarMode == .anchored ? .locked : .hidden
        super.init(nibName: nil, bundle: nil)
        hover.needsUpdate = { [weak self] in self?.updatePresentation() }
        model.showsSidebarPreview = { [weak self] in self?.sidebarPreview != nil }
        toolTipController.canPresent = { [weak self] inSidebar in
            guard let self else { return false }
            let transitioningLibrary = libraryProgress > 0 && libraryProgress < 1
            return !isPaging && !transitioningLibrary && spaceCreationFade == nil && resizingWidth == nil
                && (!inSidebar || ((sidebarPresentation != .hidden || libraryProgress >= 1) && holds.isEmpty))
                && model.features.commandBar.bar == nil && model.dialog == nil && model.extensionRequest == nil
        }
        pager.windowProvider = { [weak self] in self?.viewIfLoaded?.window }
        pager.positionUpdateHandler = { [weak self] position in
            guard let self else { return }
            toolTipController.dismiss()
            let previousProgress = libraryProgress
            pagerPosition = position
            if pager.isTracking, model.features.commandBar.bar != nil, libraryProgress > previousProgress,
                model.librarySection == nil, model.lastLibrarySection == .spaces
            {
                model.features.commandBar.close()
            }
            updatePull()
            updateDock()
        }
        pager.pageSelectionHandler = { [weak self] page in
            guard let self else { return }
            switch page {
            case .home:
                guard model.librarySection == nil else { return }
                model.viewLibrary()
                if model.librarySection == .spaces { model.features.commandBar.close() }
            case .space(let id):
                guard model.features.spaces.creation == nil else { return pendingSpaceSelection = id }
                model.exitLibrary()
                model.selectSpace(id)
            case .spaceCreation:
                pendingSpaceSelection = nil
            }
        }
        pager.trackingStateUpdateHandler = { [weak self] in
            guard let self else { return }
            let paging = pager.isTracking || pager.isAnimating
            if paging { toolTipController.dismiss() }
            if isPaging != paging {
                isPaging = paging
                hoverRelease?.cancel()
                if paging {
                    holdsHover = true
                } else {
                    hoverRelease = Task {
                        try? await Task.sleep(for: .milliseconds(250))
                        guard !Task.isCancelled else { return }
                        rereadPointer()
                        holdsHover = false
                    }
                }
            }
            if pager.isTracking, model.features.spaces.creation != nil { spaceCreationSwiped = true }
            if !pager.isTracking, !pager.isAnimating, let id = pendingSpaceSelection {
                pendingSpaceSelection = nil
                model.selectSpace(id)
            }
            trackPull()
            updatePages()
        }
        pager.scrollingShouldBegin = { [weak self] in self?.scrollingShouldBegin($0) ?? false }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func loadView() {
        let content = NSHostingView(rootView: content(self))
        content.sizingOptions = []
        content.autoresizingMask = [.width, .height]
        view = KeyboardShortcutInterceptionView(keyBindings: model.keyBindings)
        view.addSubview(content)
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        if size != view.bounds.size { size = view.bounds.size }
    }

    override func wantsForwardedScrollEvents(for axis: NSEvent.GestureAxis) -> Bool { axis == .horizontal }

    override func scrollWheel(with event: NSEvent) {
        if !pager.scrollWheel(with: event) { super.scrollWheel(with: event) }
    }

    private func scrollingShouldBegin(_ event: NSEvent) -> Bool {
        guard model.features.spaces.creation?.phase != .animating, spaceCreationFade == nil else { return false }
        if isOverSidebar(event) { return true }
        return libraryProgress != 0 && !(swipeablePeekID != nil && isOverPeekContent(event))
    }

    private func isOverSidebar(_ event: NSEvent) -> Bool {
        let point = CGPoint(x: event.locationInWindow.x, y: view.bounds.height - event.locationInWindow.y)
        let inset = sidebarPresentation == .floating ? Self.floatingInset : 0
        let sidebar = CGRect(x: 0, y: 0, width: sidebarWidth, height: view.bounds.height - 2 * inset)
        return sidebarPresentation != .hidden && sidebar.offsetBy(dx: inset, dy: inset).contains(point)
    }

    private func isOverPeekContent(_ event: NSEvent) -> Bool {
        guard !isOverSidebar(event) else { return false }
        if model.showingArchive || libraryProgress == 0 { return true }
        let libraryWidth = libraryWidth(for: model.librarySection ?? model.lastLibrarySection)
        return event.locationInWindow.x >= libraryWidth * libraryProgress
    }

    private var swipeablePeekID: UUID? {
        guard let peek = model.peek, model.features.commandBar.bar == nil, model.dialog == nil,
            model.extensionRequest == nil,
            viewIfLoaded?.window?.attachedSheet == nil
        else { return nil }
        return peek.id
    }

    private func handlePeekSwipe(_ event: NSEvent) -> Bool {
        let id = swipeablePeekID
        return peekSwipe.handle(event, pageID: id, startsInContent: isOverPeekContent(event)) { [weak self] in
            guard let self else { return }
            if let id, swipeablePeekID == id { model.features.peek.close(animated: false) } else { peekSwipe.cancel() }
        }
    }

    var sidebarScrollOffset: CGFloat {
        CGFloat(leadingSpace) * sidebarWidth + max(pagerPosition - Self.homeWidth, 0)
    }

    var sidebarPages: [WindowLayoutPage] {
        var pages = model.spaceIDs.map(WindowLayoutPage.space)
        if let index = model.features.spaces.creationIndex { pages.insert(.spaceCreation, at: index) }
        return pages
    }

    var sidebarPage: CGFloat { sidebarScrollOffset / sidebarWidth }

    func dockSelectionTransition(in pages: [WindowLayoutPage]) -> (
        current: WindowLayoutPage, selection: [WindowLayoutPage: CGFloat]
    )? {
        guard pager.isAnimating, !pager.isTracking,
            let source = pager.animatedSelectionSource, case .space = source,
            let destination = pager.selectedPageID, case .space = destination,
            let from = pages.firstIndex(of: source), let to = pages.firstIndex(of: destination), from != to
        else { return nil }
        let progress = min(max((sidebarPage - CGFloat(from)) / CGFloat(to - from), 0), 1)
        return (progress < 0.5 ? source : destination, [source: 1 - progress, destination: progress])
    }

    var spaceCreationProgress: CGFloat {
        guard let index = model.features.spaces.creationIndex else { return 0 }
        return max(0, 1 - abs(sidebarPage - CGFloat(index)))
    }

    private(set) var dockSpaceCreationProgress: CGFloat = 0
    private var spaceCreationSwiped = false
    @ObservationIgnored private let dockTicker = DisplayLinkTicker()
    @ObservationIgnored private var dockEase: (from: CGFloat, to: CGFloat, start: CFTimeInterval)?

    private func updateDock() {
        if spaceCreationSwiped, model.features.spaces.creation != nil {
            (dockEase, dockSpaceCreationProgress) = (nil, spaceCreationProgress)
            return dockTicker.stop()
        }
        let target: CGFloat = model.features.spaces.creation == nil ? 0 : 1
        guard target != (dockEase?.to ?? dockSpaceCreationProgress) else { return }
        guard let window = view.window else { return dockSpaceCreationProgress = target }
        dockEase = (dockSpaceCreationProgress, target, CACurrentMediaTime())
        dockTicker.start(in: window) { [weak self] in
            guard let self, let ease = dockEase else { return }
            let time = CACurrentMediaTime() - ease.start
            let omega = 2 * Double.pi / 0.3
            let damped = omega * (1 - 0.9 * 0.9).squareRoot()
            let left = exp(-0.9 * omega * time) * (cos(damped * time) + 0.9 * omega / damped * sin(damped * time))
            guard abs(left * (ease.to - ease.from)) > 0.001 || time < 0.15 else {
                (dockEase, dockSpaceCreationProgress) = (nil, ease.to)
                return dockTicker.stop()
            }
            dockSpaceCreationProgress = ease.to - (ease.to - ease.from) * left
        }
    }

    var libraryProgress: CGFloat { max(Self.homeWidth - pagerPosition, 0) / Self.homeWidth }

    private var spaceTheme: WindowTheme {
        if model.librarySection == .spaces, homeOrder != nil, let beside = model.spaceIDs.dropFirst(leadingSpace).first
        {
            return model.features.spaces.theme(of: SpaceID(beside))
        }
        return theme(of: .space(model.selectedSpaceID))
    }

    private func spaceCreationTheme(_ creation: SpaceCreation?) -> WindowTheme {
        creation.flatMap { $0.styleEditor.theme(using: AppKitThemeColors()) } ?? .default
    }

    var spaceCreationFade: SpaceCreationFade? {
        if let runningFade { return runningFade }
        if model.features.spaces.creation != nil, laidOutSpaceCreation == nil, !spaceCreationSwiped {
            return SpaceCreationFade(
                panel: nil,
                themes: (theme(of: .space(model.selectedSpaceID)), spaceCreationTheme(model.features.spaces.creation)))
        }
        if model.features.spaces.creation == nil, let panel = laidOutSpaceCreation, panel.phase == .editing,
            pager.selectedPageID == .spaceCreation
        {
            return SpaceCreationFade(
                panel: panel, themes: (spaceCreationTheme(panel), theme(of: .space(model.selectedSpaceID))))
        }
        return nil
    }

    var addressFieldShift: CGFloat? {
        if spaceCreationFade != nil { return 0 }
        guard model.features.spaces.creation != nil, spaceCreationSwiped,
            let index = model.features.spaces.creationIndex
        else { return nil }
        let beside = sidebarPage <= CGFloat(index) ? index - 1 : index + 1
        return (CGFloat(beside) - sidebarPage) * sidebarWidth
    }

    var chromeTheme: WindowTheme {
        if let fade = spaceCreationFade { return fade.theme < 0.5 ? fade.themes.from : fade.themes.to }
        guard model.features.spaces.creation != nil else { return spaceTheme }
        let pages = sidebarPages
        guard spaceCreationSwiped, !pages.isEmpty else { return spaceCreationTheme(model.features.spaces.creation) }
        return theme(of: pages[min(max(Int(sidebarPage.rounded()), 0), pages.count - 1)])
    }

    private func theme(of page: WindowLayoutPage) -> WindowTheme {
        switch page {
        case .space(let id): model.holdsSpace(id) ? model.features.spaces.theme(of: SpaceID(id)) : .default
        case .spaceCreation: spaceCreationTheme(model.features.spaces.creation)
        case .home: .default
        }
    }

    var backgroundThemes: (base: WindowTheme, blend: (theme: WindowTheme, progress: CGFloat)?) {
        if let fade = spaceCreationFade { return (fade.themes.from, (fade.themes.to, fade.theme)) }
        if libraryProgress > 0, model.librarySection != nil || !pager.isTracking { return (spaceTheme, nil) }
        return spaceThemes
    }

    private var spaceThemes: (base: WindowTheme, blend: (theme: WindowTheme, progress: CGFloat)?) {
        let pages = sidebarPages
        guard let restingSpaceID, !pages.isEmpty else { return (spaceTheme, nil) }
        let themes = pages.map(theme(of:))
        let last = pages.count - 1
        let page = min(max(sidebarPage, 0), CGFloat(last))
        let from: Int
        let to: Int
        if !pager.isTracking, restingSpaceID != model.selectedSpaceID,
            let source = pages.firstIndex(of: .space(restingSpaceID)),
            let destination = pages.firstIndex(of: .space(model.selectedSpaceID))
        {
            from = source
            to = destination
        } else {
            from = Int(page.rounded(.down))
            to = min(from + 1, last)
        }
        guard from != to else { return (themes[from], nil) }
        let progress = (page - CGFloat(from)) / CGFloat(to - from)
        if progress <= 0 { return (themes[from], nil) }
        if progress >= 1 { return (themes[to], nil) }
        return (themes[from], (themes[to], progress))
    }

    private func updatePages() {
        let spaces = model.spaceIDs
        let sidebarPages = sidebarPages
        let index = sidebarPages.firstIndex(of: .space(model.selectedSpaceID)) ?? 0
        if model.features.spaces.creation == nil { pendingSpaceSelection = nil }
        let target: WindowLayoutPage =
            model.librarySection != nil
            ? .home
            : model.features.spaces.creation == nil
                ? .space(model.selectedSpaceID) : pendingSpaceSelection.map { .space($0) } ?? .spaceCreation
        if let id = iconPickerSpaceID, pager.isTracking || target != .space(id) { iconPickerSpaceID = nil }
        let throughHome = target == .home || pager.selectedPageID == .home
        if pager.selectedPageID != target {
            leadingSpace = throughHome ? index : 0
            if target == .home { homeOrder = spaces }
        } else if target == .home, !pager.isTracking {
            let order = spaces
            if homeOrder == nil { homeOrder = order } else if homeOrder != order { leadingSpace = 0 }
        } else if target != .home, !pager.isTracking, !pager.isAnimating {
            leadingSpace = 0
        }
        if target != .home { homeOrder = nil }
        if model.features.spaces.creation == nil, spaceCreationSwiped { spaceCreationSwiped = false }
        let home = PageSwipeController<WindowLayoutPage>.Page(id: .home, width: Self.homeWidth)
        let pages =
            [home] + sidebarPages[min(leadingSpace, sidebarPages.count)...].map { .init(id: $0, width: sidebarWidth) }
        let closing = laidOutSpaceCreation.flatMap { model.features.spaces.creation == nil ? $0 : nil }
        let shownPanel =
            pager.selectedPageID == .spaceCreation || (runningFade != nil && runningFade?.panel == nil)
        laidOutSpaceCreation = model.features.spaces.creation
        pager.setPages(pages, selecting: target, settling: Self.spaceCreationCloseSpring)
        if let closing, closing.phase == .editing, shownPanel, pager.selectedPageID == target {
            fadeSpaceCreation(SpaceCreationFade(panel: closing, themes: (.default, theme(of: target))))
            pager.select(target, animated: false, notifying: false)
        } else if target == .spaceCreation, pager.selectedPageID != target {
            if let runningFade, runningFade.panel == nil { return updateDock() }
            let space = WindowLayoutPage.space(model.selectedSpaceID)
            fadeSpaceCreation(SpaceCreationFade(panel: nil, themes: (theme(of: space), .default)))
            pager.select(space, animated: pager.selectedPageID != .home, notifying: false)
        } else if pager.selectedPageID != target {
            let settle = PageSwipeController<WindowLayoutPage>.settle
            pager.select(target, animated: true, spring: throughHome ? Self.homeSpring : settle)
        }
        if !pager.isTracking, !pager.isAnimating, restingSpaceID != model.selectedSpaceID {
            restingSpaceID = model.selectedSpaceID
        }
        updateDock()
    }

    private func updatePull() {
        var overshoot: CGFloat = 0
        if pullAllowed == true, let last = pager.pages.last, let origin = pager.origin(of: last.id) {
            overshoot = max(pagerPosition - origin, 0)
        }
        spaceCreationPull.progress = min(overshoot / 20, 1)
        springPull(to: min(overshoot / 13.5, 1))
        guard pager.isTracking else { return }
        let armed = spaceCreationPull.progress >= 1
        guard armed != (pullArmedAt != nil) else { return }
        pullArmedAt = armed ? CACurrentMediaTime() : nil
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
    }

    private func springPull(to target: CGFloat) {
        guard target != pullTarget, let window = view.window else { return }
        pullTarget = target
        pullTicker.start(in: window) { [weak self] in
            guard let self else { return }
            let now = CACurrentMediaTime()
            let dt = min(now - (pullTick ?? now), 1.0 / 60)
            pullTick = now
            let omega = 2 * Double.pi / 0.4
            let offset = spaceCreationPull.reveal - pullTarget
            pullVelocity += (-omega * omega * offset - 2 * 0.8 * omega * pullVelocity) * dt
            let reveal = spaceCreationPull.reveal + pullVelocity * dt
            if abs(reveal - pullTarget) < 0.001, abs(pullVelocity) < 0.01 {
                spaceCreationPull.reveal = pullTarget
                (pullVelocity, pullTick) = (0, nil)
                pullTicker.stop()
            } else {
                spaceCreationPull.reveal = reveal
            }
        }
    }

    private func trackPull() {
        guard !pager.isTracking else {
            if pullAllowed == nil {
                let last = model.spaceIDs.last.map(WindowLayoutPage.space)
                pullAllowed =
                    model.features.spaces.creation == nil && model.isRegular
                    && pager.selectedPageID == last
            }
            return
        }
        pullAllowed = nil
        let armedAt = pullArmedAt
        pullArmedAt = nil
        guard let armedAt, CACurrentMediaTime() - armedAt > 0.1 else { return }
        model.features.spaces.beginCreation()
    }

    private func fadeSpaceCreation(_ fade: SpaceCreationFade) {
        toolTipController.dismiss()
        guard let window = view.window else { return finishSpaceCreationFade() }
        let now = CACurrentMediaTime()
        let start = runningFade == nil ? now : now - max(0, 0.25 - (now - fadeStart))
        (runningFade, fadeStart) = (fade, start)
        fadeTicker.start(in: window) { [weak self] in
            guard let self, runningFade != nil else { return }
            let time = CACurrentMediaTime() - start
            runningFade?.pages = Self.ease(time / 0.2)
            runningFade?.theme = Self.ease(time / 0.25)
            if time >= 0.25 { finishSpaceCreationFade() }
        }
    }

    private func finishSpaceCreationFade() {
        fadeTicker.stop()
        runningFade = nil
        if model.features.spaces.creation != nil, pendingSpaceSelection == nil, pager.selectedPageID != .spaceCreation {
            pager.select(.spaceCreation, animated: false, notifying: false)
        }
    }

    private static func ease(_ time: CGFloat) -> CGFloat {
        let t = min(max(time, 0), 1)
        return t * t * (3 - 2 * t)
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        guard monitor == nil, let window = view.window else { return }
        toolTipController.window = window
        window.acceptsMouseMovedEvents = true
        let events: NSEvent.EventTypeMask = [
            .mouseMoved, .leftMouseDragged, .scrollWheel, .leftMouseDown, .rightMouseDown, .otherMouseDown, .keyDown,
        ]
        monitor = NSEvent.addLocalMonitorForEvents(matching: events) { [weak self] event in
            guard let self, !trackingSidebarPreviewMenu else { return event }
            if event.type == .keyDown, event.keyCode == 53, event.window === view.window,
                let preview = sidebarPreview, model.holdsTab(preview.id)
            {
                dismissSidebarPreview()
                return nil
            }
            if sidebarPreview != nil, [.leftMouseDown, .rightMouseDown, .otherMouseDown].contains(event.type) {
                let point = CGPoint(x: event.locationInWindow.x, y: size.height - event.locationInWindow.y)
                if event.window !== view.window || !sidebarPreviewFrame.contains(point) { dismissSidebarPreview() }
            }
            if event.type == .scrollWheel {
                toolTipController.dismiss()
                guard event.window === view.window else { return event }
                if handlePeekSwipe(event) { return nil }
                let isWheel = event.phase.isEmpty && event.momentumPhase.isEmpty
                return isWheel && pager.scrollWheel(with: event) ? nil : event
            }
            if event.type == .mouseMoved {
                toolTipController.handlePointerMoved()
                holds.remove(.drag)
                trackPointer()
                return event
            }
            toolTipController.dismiss()
            if event.type == .leftMouseDragged { trackPointer() }
            return event
        }
        func observe(
            _ name: Notification.Name, _ object: NSWindow?,
            _ handle: @escaping @MainActor @Sendable (WindowLayoutController) -> Void
        ) {
            observers.append(
                NotificationCenter.default.addObserver(forName: name, object: object, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self.map(handle) }
                })
        }
        observe(NSWindow.didBecomeKeyNotification, window) { $0.trackPointer() }
        observe(NSWindow.didResignKeyNotification, window) {
            $0.peekSwipe.cancel()
            if !$0.trackingSidebarPreviewMenu { $0.dismissSidebarPreview() }
            $0.toolTipController.dismiss()
            $0.trackPointer()
        }
        observe(NSWindow.willMoveNotification, window) { $0.toolTipController.dismiss() }
        observe(NSWindow.willStartLiveResizeNotification, window) { $0.toolTipController.dismiss() }
        observe(NSWindow.willCloseNotification, window) { $0.toolTipController.tearDown() }
        observe(NSApplication.didResignActiveNotification, nil) { $0.toolTipController.dismiss() }
        observe(NSMenu.didBeginTrackingNotification, nil) {
            $0.toolTipController.dismiss()
            if !$0.trackingSidebarPreviewMenu { $0.setHold(.menu, $0.view.window?.isKeyWindow == true) }
        }
        observe(NSMenu.didEndTrackingNotification, nil) { $0.setHold(.menu, false) }
        observeModel()
        observeSpaceStyleEditor()
        observeWindowAppearance()
        appAppearance = NSApplication.shared.observe(\.effectiveAppearance) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.updateWindowAppearance() }
        }
    }

    override func viewDidDisappear() {
        super.viewDidDisappear()
        peekSwipe.cancel()
        dismissSidebarPreview()
        toolTipController.tearDown()
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
        appAppearance = nil
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
    }

    func setSidebarMode(_ mode: SidebarMode) {
        model.setSidebarMode(mode)
        trackPointer()
    }

    func toggleSidebar() {
        setSidebarMode(model.sidebarMode == .anchored ? .noChrome : .anchored)
    }

    var sidebarWidth: CGFloat { resizingWidth ?? model.sidebarWidth }

    func libraryWidth(for section: LibrarySection) -> CGFloat {
        let content = section == .spaces ? SpaceManagementSpacesPage.contentWidth(for: model.spaceIDs.count) : 0
        return max(417, min(size.width - 56, content))
    }

    func resizeSidebar(by translation: CGFloat, velocity: CGFloat) {
        toolTipController.dismiss()
        var state = resize ?? SidebarResizeState(width: model.sidebarWidth, mode: model.sidebarMode)
        let width = state.width(for: translation, velocity: velocity)
        resize = state
        if let width { resizingWidth = width }
        isPreviewingGestureHiddenSidebar = width == nil
        updatePages()
        updatePresentation()
    }

    func endSidebarResize() {
        if isPreviewingGestureHiddenSidebar {
            model.setSidebarMode(.noChrome)
        } else if let resizingWidth {
            model.setSidebarWidth(resizingWidth)
        }
        (resize, resizingWidth, isPreviewingGestureHiddenSidebar) = (nil, nil, false)
        updatePages()
        trackPointer()
    }

    func resetSidebarWidth() {
        toolTipController.dismiss()
        model.setSidebarWidth(SidebarResizeState.resetWidth)
    }

    var allowsTabPreview: Bool {
        !isPaging && sidebarPresentation != .hidden && model.features.spaces.creation == nil
            && model.librarySection == nil
            && model.peek == nil && !model.coversWindow && holds.subtracting([.sidebarPreview]).isEmpty
    }

    func showSidebarPreview(_ id: UUID, at anchor: CGRect) {
        guard sidebarPreview?.id != id, let window = view.window, window.isKeyWindow,
            holds.subtracting([.sidebarPreview]).isEmpty, !isPaging, sidebarPresentation != .hidden,
            !model.coversWindow, model.librarySection == nil
        else { return }
        if sidebarPreview == nil { model.focus.keepResponder(of: window) }
        sidebarPreviewExit?.cancel()
        sidebarPreviewFrame = .zero
        sidebarPreview = (id, anchor)
        setHold(.sidebarPreview, true)
    }

    func trackSidebarPreviewMenu(_ tracking: Bool) {
        trackingSidebarPreviewMenu = tracking
        sidebarPreviewExit?.cancel()
        if !tracking, let preview = sidebarPreview { leaveSidebarPreview(preview.id) }
    }

    func leaveSidebarPreview(_ id: UUID) {
        guard !trackingSidebarPreviewMenu, sidebarPreview?.id == id else { return }
        sidebarPreviewExit?.cancel()
        sidebarPreviewExit = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled, let self, let preview = sidebarPreview, preview.id == id,
                let location = view.window?.mouseLocationOutsideOfEventStream
            else { return }
            let point = CGPoint(x: location.x, y: size.height - location.y)
            if !preview.anchor.contains(point), !sidebarPreviewFrame.contains(point) { dismissSidebarPreview() }
        }
    }

    func dismissSidebarPreview() {
        guard sidebarPreview != nil else { return }
        sidebarPreviewExit?.cancel()
        sidebarPreview = nil
        sidebarPreviewFrame = .zero
        setHold(.sidebarPreview, false)
        model.focus.restoreResponder(in: view.window, eligible: !model.coversWindow)
    }

    func setHold(_ hold: Hold, _ held: Bool) {
        if held {
            if hold != .sidebarPreview { dismissSidebarPreview() }
            holds.insert(hold)
            toolTipController.dismiss()
        } else {
            holds.remove(hold)
        }
        updatePresentation()
    }

    func holdFloatingSidebarForWindowDrag() {
        guard sidebarPresentation == .floating, holds.insert(.windowDrag).inserted else { return }
        Task { [weak self] in
            while NSEvent.pressedMouseButtons & 1 != 0 {
                try? await Task.sleep(for: .milliseconds(32))
            }
            guard let self else { return }
            holds.remove(.windowDrag)
            trackPointer()
        }
    }

    func revealCurrentTab() {
        guard model.sidebarMode != .anchored else { return }
        revealingCurrentTab?.cancel()
        revealingCurrentTab = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled, let self else { return }
            revealingCurrentTab = nil
            trackPointer()
        }
        updatePresentation()
    }

    func dismissSidebar() {
        guard sidebarPresentation == .floating else { return }
        sidebarPresentation = .hidden
        trackPointer()
    }

    private func observeWindowAppearance() {
        withObservationTracking {
            updateWindowAppearance()
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeWindowAppearance() }
        }
    }

    private func updateWindowAppearance() {
        guard let window = view.window else { return }
        let app = NSApplication.shared
        let appearance =
            chromeTheme.windowAppearance.flatMap { NSAppearance(named: $0.resolved(against: app.effectiveAppearance)) }
            ?? app.appearance
        if window.appearance?.name != appearance?.name { window.appearance = appearance }
    }

    private func observeSpaceStyleEditor() {
        let spaceID = withObservationTracking {
            model.features.spaces.styling.flatMap { $0.origin == .sidebar ? $0.space.rawValue : nil }
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeSpaceStyleEditor() }
        }
        updateSpaceStyleEditorPopover(for: spaceID)
    }

    private func updateSpaceStyleEditorPopover(for presentation: UUID?) {
        guard presentation != spaceStyleEditorPopover?.spaceID else { return }
        toolTipController.dismiss()
        if let shown = spaceStyleEditorPopover {
            spaceStyleEditorPopover = nil
            shown.popover.close(notifying: false)
        }
        trackPointer()
        guard let spaceID = presentation, let window = view.window else { return }
        let popover = SpaceStyleEditorPopover(
            hidesArrow: true, pageView: { [weak model] in model?.features.chrome.frontPage?.view },
            onClose: { [weak self] in
                self?.spaceStyleEditorPopover = nil
                self?.model.features.spaces.dismissStyleEditor()
                self?.trackPointer()
            }
        ) { WindowSpaceStyleEditorView(spaces: model.features.spaces) }
        spaceStyleEditorPopover = (spaceID, popover)
        let docked = model.sidebarMode == .anchored
        let left = docked ? 0 : Self.floatingInset
        let height = window.contentLayoutRect.height
        let pointer = min(max(window.mouseLocationOutsideOfEventStream.y, 0), height - 1)
        let rect = view.convert(NSRect(x: left, y: pointer, width: sidebarWidth, height: 1), from: nil)
        popover.show(relativeTo: rect, of: view)
    }

    private func observeModel() {
        withObservationTracking {
            _ = (
                model.sidebarMode, model.librarySection, model.selectedTabID, model.selectedSpaceID, model.sidebarWidth
            )
            _ = model.permissionRequest
            _ = model.spaceIDs
            _ = model.features.spaces.creation
            _ = (model.features.commandBar.bar, model.dialog, model.extensionRequest, model.peek)
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.toolTipController.dismiss()
                self?.observeModel()
            }
        }
        peekSwipe.validate(pageID: swipeablePeekID)
        updatePages()
        updatePresentation()
    }

    private func trackPointer() {
        guard let window = view.window else { return }
        var point: CGPoint?
        if window.isKeyWindow, NSApplication.shared.isActive {
            let location = window.mouseLocationOutsideOfEventStream
            point = CGPoint(x: location.x, y: view.bounds.height - location.y)
        }
        let menuBar = NSApplication.shared.mainMenu?.menuBarHeight ?? 0
        let ceiling = min((window.screen?.frame.height ?? 0) - menuBar, window.frame.maxY + 50)
        let roomAbove = ceiling - window.frame.maxY
        hover.move(
            to: point,
            in: WindowHoverTracker.Geometry(
                size: view.bounds.size,
                sidebarWidth: model.sidebarMode == .anchored && !isPreviewingGestureHiddenSidebar
                    ? sidebarWidth : sidebarPresentation == .floating ? sidebarWidth + 80 : 0,
                showsToolbar: PageToolbar.isShown, roomAbove: roomAbove > 10 ? roomAbove : 0))
        updatePresentation()
    }

    private var derivedPresentation: SidebarPresentation {
        if model.sidebarMode == .anchored { return isPreviewingGestureHiddenSidebar ? .hidden : .locked }
        let floating = sidebarPresentation == .floating
        let allowTop = !PageToolbar.isShown || model.selectedTabID != nil
        let prompts = model.permissionRequest != nil && !PageToolbar.isShown
        let editsTheme = model.features.spaces.styling?.origin == .sidebar
        if hover.reveals(active: floating, allowTop: allowTop) || model.selectedTabID == nil || prompts || editsTheme
            || revealingCurrentTab != nil
        {
            return .floating
        }
        return floating && (!holds.isEmpty || model.features.commandBar.bar?.anchor != nil) ? .floating : .hidden
    }

    private func rereadPointer() {
        guard let window = view.window,
            let moved = NSEvent.mouseEvent(
                with: .mouseMoved, location: window.mouseLocationOutsideOfEventStream, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                eventNumber: 0, clickCount: 0, pressure: 0)
        else { return }
        window.sendEvent(moved)
    }

    private func updatePresentation() {
        let (old, new) = (sidebarPresentation, derivedPresentation)
        guard new != old else { return }
        toolTipController.dismiss()
        if new == .hidden { iconPickerSpaceID = nil }
        if old == .locked || new == .locked {
            sidebarPresentation = new
        } else {
            withAnimation(Self.hoverAnimation) { sidebarPresentation = new }
        }
    }
}

struct SpaceCreationFade {
    let panel: SpaceCreation?
    let themes: (from: WindowTheme, to: WindowTheme)
    var pages: CGFloat = 0
    var theme: CGFloat = 0
}

extension WindowLayoutController: ToolTipOwner {
    var toolTipTheme: WindowTheme { chromeTheme }
}

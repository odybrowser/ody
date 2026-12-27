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
    static let homeWidth: CGFloat = 417
    static let homeSpring = (response: 0.205, damping: 1.0)
    static let spaceCreationCloseSpring = (response: 0.175, damping: 1.0)
    static let lockAnimation = Animation.easeInOut(duration: 0.18)
    static let hoverAnimation = Animation.spring(response: 0.17, dampingFraction: 0.8)

    @ObservationIgnored let model: any WindowLayoutHost
    @ObservationIgnored let content: (WindowLayoutController) -> AnyView
    private(set) var size = CGSize.zero
    var sidebarPresentation: SidebarPresentation
    var resizingWidth: CGFloat?
    var isPreviewingGestureHiddenSidebar = false
    @ObservationIgnored var resize: SidebarResizeState?
    @ObservationIgnored let pager = PageSwipeController<WindowLayoutPage>()
    @ObservationIgnored let peekSwipe = PeekDismissSwipe()
    var pagerPosition = homeWidth
    private(set) var isPaging = false
    private(set) var holdsHover = false
    @ObservationIgnored var hoverRelease: Task<Void, Never>?
    var leadingSpace = 0
    var restingSpaceID: UUID?
    var homeOrder: [UUID]?
    var spaceCreationPull: (progress: CGFloat, reveal: CGFloat) = (0, 0)
    @ObservationIgnored var pullTarget: CGFloat = 0
    @ObservationIgnored var pullVelocity: CGFloat = 0
    @ObservationIgnored var pullTick: CFTimeInterval?
    @ObservationIgnored let pullTicker = DisplayLinkTicker()
    @ObservationIgnored var pullArmedAt: CFTimeInterval?
    @ObservationIgnored var pullAllowed: Bool?
    var runningFade: SpaceCreationFade?
    @ObservationIgnored let fadeTicker = DisplayLinkTicker()
    @ObservationIgnored var fadeStart: CFTimeInterval = 0
    @ObservationIgnored var laidOutSpaceCreation: SpaceCreation?
    @ObservationIgnored var pendingSpaceSelection: UUID?
    @ObservationIgnored var spacesPageScroll: CGFloat = 0
    var iconPickerSpaceID: UUID?
    @ObservationIgnored let hover = WindowHoverTracker()
    @ObservationIgnored let toolTipController = OdyToolTipController()
    @ObservationIgnored var holds: Set<Hold> = []
    @ObservationIgnored var revealingCurrentTab: Task<Void, Never>?
    @ObservationIgnored var spaceStyleEditorPopover: (spaceID: UUID, popover: SpaceStyleEditorPopover)?
    var sidebarPreview: (id: UUID, anchor: CGRect)?
    @ObservationIgnored var sidebarPreviewFrame = CGRect.zero
    @ObservationIgnored var trackingSidebarPreviewMenu = false
    @ObservationIgnored var sidebarPreviewExit: Task<Void, Never>?
    @ObservationIgnored var monitor: Any?
    @ObservationIgnored var observers: [NSObjectProtocol] = []
    @ObservationIgnored var appAppearance: NSKeyValueObservation?
    var dockSpaceCreationProgress: CGFloat = 0
    var spaceCreationSwiped = false
    @ObservationIgnored let dockTicker = DisplayLinkTicker()
    @ObservationIgnored var dockEase: (from: CGFloat, to: CGFloat, start: CFTimeInterval)?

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
}

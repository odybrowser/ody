import AppKit
import OdyApplication

@MainActor
final class LittleWindowPresenter {
    private let window: LittleBrowserWindow
    private let layout: ModalWindowLayoutController
    private let little: LittleController
    private let session: () -> LittleBrowserSession?
    private let isPresented: () -> Bool
    private var isPlacing = false
    private var opening: (source: NSPoint, frame: NSRect)?

    init(
        window: LittleBrowserWindow, card: ModalV2HostView, little: LittleController,
        session: @escaping () -> LittleBrowserSession?, isPresented: @escaping () -> Bool
    ) {
        self.window = window
        self.little = little
        self.session = session
        self.isPresented = isPresented
        layout = ModalWindowLayoutController(window: window, card: card)
        window.onCancel = { [weak little] in little?.showsMoveMenu = false }
        window.dismiss = { [weak self] finish in
            if let self { dismiss(finish) } else { finish() }
        }
    }

    func show(isNew: Bool) {
        window.show(on: session()?.screen, isNew: isNew)
    }

    func open(at frame: NSRect) {
        if case .center(let source) = session()?.preferredFrame.anchor {
            isPlacing = true
            layout.apply(.screen(contentRect: frame))
            opening = (source, frame)
        } else {
            place(at: frame)
        }
        observePresentation()
        show(isNew: true)
        guard let opening else { return }
        self.opening = nil
        layout.apply(.screen(contentRect: opening.frame))
        layout.present(from: opening.source) { [weak self, layout] in
            layout.apply(.intrinsic(rect: opening.frame))
            layout.endTransition()
            self?.isPlacing = false
        }
    }

    func saveFrame() {
        guard isPresented(), !isPlacing, !window.styleMask.contains(.fullScreen) else { return }
        LittleBrowserFrame.save(window.frame)
    }

    private func place(at frame: NSRect) {
        isPlacing = true
        window.setFrame(frame, display: true)
        isPlacing = false
    }

    private func observePresentation() {
        let presented = withObservationTracking {
            isPresented()
        } onChange: { [weak self] in
            Task { @MainActor in self?.observePresentation() }
        }
        guard presented, window.minSize != LittleBrowserFrame.minSize else { return }
        if window.frame.size == LittleBrowserFrame.barSize {
            place(at: LittleBrowserFrame.page(growingFrom: window.frame, on: window.screen))
        }
        window.minSize = LittleBrowserFrame.minSize
        Task { [weak little] in
            try? await Task.sleep(for: .seconds(0.3))
            little?.showTipIfDue()
        }
    }

    private func dismiss(_ finish: @escaping () -> Void) {
        guard window.isVisible, !window.isMiniaturized, !window.styleMask.contains(.fullScreen) else {
            return finish()
        }
        if window.isKeyWindow {
            window.level = .floating
            window.isFloatingPanel = true
        }
        guard case .center(let source) = session()?.preferredFrame.anchor else { return finish() }
        isPlacing = true
        if !layout.isScreenSized { layout.apply(.screen(contentRect: window.frame)) }
        layout.dismiss(to: source, completion: finish)
    }
}

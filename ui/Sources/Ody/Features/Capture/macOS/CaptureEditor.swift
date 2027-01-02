import AVFoundation
import OdyCapture
import OdyDomain
import SwiftUI
import UniformTypeIdentifiers

struct CaptureEditor: View {
    let result: CapturedRegion
    let palette: WindowTheme.PrimaryColorPalette
    let library: CaptureLibrary
    let cancel: () -> Void
    let copy: (CGImage) -> Bool
    let save: (CaptureEdit) -> Bool
    let apply: (CaptureEdit) -> Void
    @State private var model: CaptureEditorModel
    @State private var feedback: CaptureEditorActions.Feedback?
    @State private var feedbackCount = 0
    @State private var importing = false
    @State private var strip = CGSize(width: 280, height: 44)

    init(
        result: CapturedRegion, memory: CaptureToolMemory, palette: WindowTheme.PrimaryColorPalette,
        library: CaptureLibrary, cancel: @escaping () -> Void, copy: @escaping (CGImage) -> Bool,
        save: @escaping (CaptureEdit) -> Bool, apply: @escaping (CaptureEdit) -> Void
    ) {
        self.result = result
        self.palette = palette
        self.library = library
        self.cancel = cancel
        self.copy = copy
        self.save = save
        self.apply = apply
        _model = State(initialValue: CaptureEditorModel(result: result, memory: memory))
    }

    var body: some View {
        GeometryReader { geometry in
            let rect = AVMakeRect(
                aspectRatio: model.renderer.size,
                insideRect: CGRect(origin: .zero, size: geometry.size).insetBy(dx: 20, dy: 20))
            let transform = model.transform(in: rect.size)
            let editing = model.editing
            let typed = editing.document[editing.textEditing]
            let grips = editing.selected?.grips(spread: CaptureMark.gripSpread / transform.a, in: editing.size) ?? []
            let handles = grips.map { handle -> CGPoint in
                let point = handle.at.applying(transform)
                return CGPoint(x: rect.minX + point.x, y: rect.minY + point.y)
            }
            let bar = CaptureEditorActions.frame(in: geometry.size, over: rect, avoiding: handles)
            let corner = CaptureToolStrip.origin(
                of: strip, in: geometry.size, over: rect, clearOf: bar, avoiding: handles)
            ZStack(alignment: .topLeading) {
                Backdrop(onClick: finish, color: .black.withAlphaComponent(0.72))
                ZStack(alignment: .topLeading) {
                    CaptureCanvas(
                        renderer: model.renderer, document: editing.document, assets: model.assets,
                        viewport: model.viewport, selected: editing.selection,
                        highlighted: model.highlighted,
                        hidden: typed.flatMap { editing.document.redacts($0) ? nil : $0.id })
                    CaptureCanvasInput(
                        focus: model.focus, events: model.events(in: rect.size, finish: finish, cancel: cancel))
                    CaptureMarkAccessibility(model: model, transform: transform)
                    CaptureTextEditor(model: model, transform: transform)
                }
                .frame(width: rect.width, height: rect.height)
                .scaleEffect(model.viewport.pinchScale)
                .background(.white)
                .background { CaptureViewportGestures(viewport: Bindable(model).viewport, enabled: !model.isBusy) }
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .position(x: rect.midX, y: rect.midY)
                CaptureToolStrip(model: model, palette: palette) { importing = true }
                    .onGeometryChange(for: CGSize.self, of: \.size) { strip = $0 }
                    .frame(width: max(0, geometry.size.width - 8), alignment: .leading)
                    .offset(x: corner.x, y: corner.y)
                CaptureEditorActions(
                    palette: palette, isSaved: result.isSaved(in: library), feedback: feedback, cancel: cancel,
                    copy: copyImage, save: saveImage, done: finish
                )
                .frame(width: bar.width, alignment: .trailing).offset(x: bar.minX, y: bar.minY)
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.image]) { response in
                defer { model.focus.take() }
                guard case .success(let file) = response else { return model.edit { $0.choose(.select) } }
                let scoped = file.startAccessingSecurityScopedResource()
                defer { if scoped { file.stopAccessingSecurityScopedResource() } }
                guard let image = NSImage(contentsOf: file)?.cgImage(forProposedRect: nil, context: nil, hints: nil)
                else { return model.edit { $0.choose(.select) } }
                model.place(image, in: rect.size)
            }
        }
        .accessibilityAction(named: "Finish Editing", finish)
        .task(id: feedbackCount) {
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { feedback = nil }
        }
    }

    private func finish() {
        guard model.settled() != result.document else { return cancel() }
        if let edit = model.composite() { apply(edit) } else { show(.renderFailed) }
    }

    private func copyImage() { show(model.composite().map { copy($0.image) } ?? false ? .copied : .copyFailed) }

    private func saveImage() {
        guard let edit = model.composite() else { return show(.renderFailed) }
        if save(edit) { show(.saved) }
    }

    private func show(_ next: CaptureEditorActions.Feedback) {
        feedback = next
        AccessibilityNotification.Announcement(next.text).post()
        feedbackCount += 1
    }
}

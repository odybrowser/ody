import AVFoundation
import AppKit
import Observation
import OdyCapture

@MainActor
@Observable
final class CaptureEditorModel {
    let renderer: CaptureRenderer
    let focus = CaptureCanvasFocus()
    private(set) var editing: CaptureEditing
    private(set) var assets: [UUID: CGImage]
    var viewport = CaptureViewport()
    var highlighted: UUID?
    private let memory: CaptureToolMemory
    private var pan: (from: CaptureViewport, at: CGPoint)?

    init(result: CapturedRegion, memory: CaptureToolMemory) {
        renderer = CaptureRenderer(original: result.original)
        assets = result.assets
        self.memory = memory
        editing = CaptureEditing(
            document: result.document, size: renderer.size, unit: result.unit, defaults: memory.defaults,
            measure: CaptureMark.measure)
    }

    var isBusy: Bool { editing.isDragging || pan != nil }

    func transform(in size: CGSize) -> CGAffineTransform { viewport.transform(image: renderer.size, in: size) }

    func edit(_ change: (inout CaptureEditing) -> Void) {
        change(&editing)
        memory.defaults = editing.defaults
    }

    func endText() {
        editing.endText()
        focus.take()
    }

    func settled() -> CaptureDocument {
        editing.settle()
        return editing.document
    }

    func composite() -> CaptureEdit? {
        editing.settle()
        return renderer.composite(editing.document, assets: assets).map {
            CaptureEdit(document: editing.document, assets: assets, image: $0)
        }
    }

    func place(_ image: CGImage, in canvas: CGSize) {
        let visible = CGRect(origin: .zero, size: canvas).applying(transform(in: canvas).inverted())
        let frame = AVMakeRect(
            aspectRatio: CGSize(width: image.width, height: image.height),
            insideRect: visible.insetBy(dx: visible.width * 0.2, dy: visible.height * 0.2))
        let id = UUID()
        assets[id] = image
        editing.place(id, in: frame)
    }

    func resetSize(_ mark: CaptureMark) {
        guard let asset = mark.asset.flatMap({ assets[$0] }) else { return }
        editing.reset(mark.id, to: CGSize(width: asset.width, height: asset.height))
    }

    private func pointer(_ location: CGPoint, _ flags: NSEvent.ModifierFlags, in canvas: CGSize) -> CapturePointer {
        let transform = transform(in: canvas)
        return CapturePointer(
            point: location.applying(transform.inverted()), scale: transform.a, constrains: flags.contains(.shift),
            duplicates: flags.contains(.option))
    }

    func events(in canvas: CGSize, finish: @escaping () -> Void, cancel: @escaping () -> Void)
        -> CaptureCanvasInput.Events
    {
        CaptureCanvasInput.Events(
            press: { [self] location, flags, clicks, panning in
                let pointer = pointer(location, flags, in: canvas)
                if panning {
                    pan = (viewport, location)
                } else if clicks == 2, let text = editing.text(at: pointer.point, scale: pointer.scale) {
                    editing.beginText(text)
                } else if !editing.press(pointer), viewport.zoom > 1 {
                    pan = (viewport, location)
                }
            },
            drag: { [self] location, flags in
                guard let pan else { return editing.drag(pointer(location, flags, in: canvas)) }
                var next = pan.from
                next.pan(by: CGSize(width: location.x - pan.at.x, height: location.y - pan.at.y), in: canvas)
                viewport = next
            },
            release: { [self] in
                pan = nil
                _ = editing.release()
            },
            cursor: { [self] location, panning in
                if panning { return .openHand }
                let pointer = pointer(location, [], in: canvas)
                return editing.cursor(at: pointer.point, scale: pointer.scale).cursor
            },
            key: { [self] key in
                switch key {
                case .delete:
                    guard let id = editing.selection else { return false }
                    editing.delete(id)
                case .duplicate:
                    guard let id = editing.selection else { return false }
                    editing.duplicate(id)
                case .copy:
                    guard let id = editing.selection else { return false }
                    editing.copy(id)
                case .cut:
                    guard let id = editing.selection else { return false }
                    editing.cut(id)
                case .paste:
                    guard editing.canPaste else { return false }
                    editing.paste()
                case .undo: editing.undo()
                case .redo: editing.redo()
                case .finish: finish()
                case .cancel: cancel()
                }
                return true
            })
    }
}

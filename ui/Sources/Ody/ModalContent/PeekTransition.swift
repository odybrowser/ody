import AppKit
import DevKit
import SwiftUI

/// Arc's `ModalV2TransitionConfiguration`: what a Peek's card grows out of and goes back to.
struct PeekSource {
    /// In `view`'s points from its top left.
    var rect: CGRect
    weak var view: NSView?
    var snapshot: NSImage?

    /// Arc's source when it has no element: 80 × 40 on a point.
    init(around point: CGPoint, in view: NSView) {
        rect = CGRect(x: point.x - 40, y: point.y - 20, width: 80, height: 40)
        self.view = view
    }

    init(rect: CGRect, in view: NSView, snapshot: NSImage?) {
        self.rect = rect
        self.view = view
        self.snapshot = snapshot
    }

    /// From the window's top left; nil once the view has left its window.
    @MainActor var frameInWindow: CGRect? { view?.windowFrame(of: rect) }
}

/// A Peek's card between its source and its place, as Arc's `ModalV2HostViewController` presents and dismisses one.
/// A card that isn't collapsed is open, so a Peek shown again with its tab never grows a second time.
@MainActor
@Observable
final class PeekTransition {
    /// Arc's expansion and collapse springs.
    static let expansion = Animation.spring(response: 0.245, dampingFraction: 0.865)
    static let collapse = Animation.spring(response: 0.225, dampingFraction: 0.895)
    /// Arc's fades of the source's picture: half the expansion's response, and 65% of the collapse's after 35%.
    static let snapshotOut = Animation.spring(response: 0.5 * 0.245, dampingFraction: 0.95)
    static let snapshotIn = Animation.spring(response: 0.65 * 0.225, dampingFraction: 0.95).delay(0.35 * 0.225)
    /// Arc's crossfade under Reduce Motion.
    private static let crossFade = Animation.easeOut(duration: 0.3)

    private(set) var sources: [UUID: PeekSource] = [:]
    /// A new card stays out of sight here until its source is known, as Arc's host view is hidden until then.
    private(set) var collapsed: Set<UUID> = []
    private(set) var dismissing: Set<UUID> = []
    @ObservationIgnored private var resolved: Set<UUID> = []
    @ObservationIgnored private var placed: Set<UUID> = []

    private static var reduceMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    func isOpen(_ id: UUID) -> Bool { !collapsed.contains(id) }

    func present(_ id: UUID, from source: @escaping @MainActor () async -> PeekSource?) {
        collapsed.insert(id)
        Task {
            let source = await source()
            guard collapsed.contains(id), !dismissing.contains(id) else { return }
            sources[id] = source
            resolved.insert(id)
            expand(id)
        }
    }

    /// The card's view is up at its source, which SwiftUI needs drawn once before it can spring from there.
    func placed(_ id: UUID) {
        placed.insert(id)
        expand(id)
    }

    private func expand(_ id: UUID) {
        guard placed.contains(id), resolved.remove(id) != nil else { return }
        withAnimation(Self.reduceMotion ? Self.crossFade : Self.expansion) { _ = collapsed.remove(id) }
    }

    /// The page closes once the card is back at its source, so the card has it to show on the way.
    func dismiss(_ id: UUID, to fallback: PeekSource?, then close: @escaping @MainActor () -> Void) {
        guard dismissing.insert(id).inserted else { return }
        if sources[id]?.frameInWindow == nil { sources[id] = fallback }
        withAnimation(Self.reduceMotion ? Self.crossFade : Self.collapse, completionCriteria: .logicallyComplete) {
            _ = collapsed.insert(id)
        } completion: { [weak self] in
            if self?.dismissing.contains(id) == true { close() }
        }
    }

    /// A page that asked before closing, or stayed, has its card back.
    func restore(_ id: UUID) {
        guard dismissing.remove(id) != nil else { return }
        withAnimation(Self.reduceMotion ? Self.crossFade : Self.expansion) { _ = collapsed.remove(id) }
    }

    /// Peeks that are gone leave nothing behind.
    func keep(_ ids: Set<UUID>) {
        resolved.formIntersection(ids)
        placed.formIntersection(ids)
        guard !Set(sources.keys).union(collapsed).union(dismissing).isSubset(of: ids) else { return }
        sources = sources.filter { ids.contains($0.key) }
        collapsed.formIntersection(ids)
        dismissing.formIntersection(ids)
    }
}

extension NSView {
    /// A rect of the view, from its top left, in its window's points from the window's top left.
    func windowFrame(of rect: CGRect) -> CGRect? {
        guard let content = window?.contentView else { return nil }
        let local = isFlipped ? rect : rect.offsetBy(dx: 0, dy: bounds.height - rect.maxY - rect.minY)
        let frame = convert(local, to: nil)
        return CGRect(x: frame.minX, y: content.bounds.height - frame.maxY, width: frame.width, height: frame.height)
    }

    /// Where the pointer is over the view, from its top left; nil outside it.
    var pointerLocation: CGPoint? {
        guard let window else { return nil }
        let point = convert(window.mouseLocationOutsideOfEventStream, from: nil)
        guard bounds.contains(point) else { return nil }
        return CGPoint(x: point.x, y: isFlipped ? point.y : bounds.height - point.y)
    }
}

extension WindowModel {
    /// As Arc's transition configuration provider: the element under the pointer in the page that opened the Peek,
    /// with its picture, or Arc's 80 × 40 on the pointer. Which of its sources Arc picks for which Peek wasn't
    /// traced; the element is the one its recordings show for a link.
    func peekSource(openedBy opener: (any Page)?) async -> PeekSource? {
        guard let opener, let point = opener.view.pointerLocation else {
            guard let content = window?.contentView, let point = content.pointerLocation else { return nil }
            return PeekSource(around: point, in: content)
        }
        let view = opener.view
        guard let rect = await opener.hoveredElementRect(at: point)?.intersection(view.bounds), rect.width >= 1,
            rect.height >= 1
        else { return PeekSource(around: point, in: view) }
        let snapshot = await withCheckedContinuation { continuation in
            opener.snapshot { continuation.resume(returning: $0) }
        }
        return PeekSource(rect: rect, in: view, snapshot: snapshot?.cropped(to: rect, of: view.bounds.size))
    }

    /// Arc's source for a dismissal without one: the middle of the opener's content.
    func peekDismissalSource(to opener: (any Page)?) -> PeekSource? {
        guard let view = opener?.view ?? window?.contentView else { return nil }
        return PeekSource(around: CGPoint(x: view.bounds.midX, y: view.bounds.midY), in: view)
    }
}

extension NSImage {
    /// The part of a picture of a view that shows `rect`, in the view's points from its top left.
    fileprivate func cropped(to rect: CGRect, of size: CGSize) -> NSImage? {
        guard let image = cgImage(forProposedRect: nil, context: nil, hints: nil), size.width > 0, size.height > 0
        else { return nil }
        let scale = CGSize(width: CGFloat(image.width) / size.width, height: CGFloat(image.height) / size.height)
        let pixels = CGRect(
            x: rect.minX * scale.width, y: rect.minY * scale.height, width: rect.width * scale.width,
            height: rect.height * scale.height
        ).integral
        return image.cropping(to: pixels).map { NSImage(cgImage: $0, size: rect.size) }
    }
}

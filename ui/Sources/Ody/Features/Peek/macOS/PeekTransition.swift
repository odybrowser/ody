import AppKit
import ODK
import SwiftUI

struct PeekSource {
    var rect: CGRect
    weak var view: NSView?
    var snapshot: NSImage?

    init(around point: CGPoint, in view: NSView) {
        rect = CGRect(x: point.x - 40, y: point.y - 20, width: 80, height: 40)
        self.view = view
    }

    init(rect: CGRect, in view: NSView, snapshot: NSImage?) {
        self.rect = rect
        self.view = view
        self.snapshot = snapshot
    }

    @MainActor var frameInWindow: CGRect? { view?.windowFrame(of: rect) }
}

@MainActor
@Observable
final class PeekTransition {
    static let expansion = Animation.spring(response: 0.245, dampingFraction: 0.865)
    static let collapse = Animation.spring(response: 0.225, dampingFraction: 0.895)
    static let snapshotOut = Animation.spring(response: 0.5 * 0.245, dampingFraction: 0.95)
    static let snapshotIn = Animation.spring(response: 0.65 * 0.225, dampingFraction: 0.95).delay(0.35 * 0.225)
    private static let crossFade = Animation.easeOut(duration: 0.3)

    private(set) var sources: [UUID: PeekSource] = [:]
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

    func placed(_ id: UUID) {
        placed.insert(id)
        expand(id)
    }

    private func expand(_ id: UUID) {
        guard placed.contains(id), resolved.remove(id) != nil else { return }
        withAnimation(Self.reduceMotion ? Self.crossFade : Self.expansion) { _ = collapsed.remove(id) }
    }

    func dismiss(_ id: UUID, to fallback: PeekSource?, then close: @escaping @MainActor () -> Void) {
        guard dismissing.insert(id).inserted else { return }
        if sources[id]?.frameInWindow == nil { sources[id] = fallback }
        withAnimation(Self.reduceMotion ? Self.crossFade : Self.collapse, completionCriteria: .logicallyComplete) {
            _ = collapsed.insert(id)
        } completion: { [weak self] in
            if self?.dismissing.contains(id) == true { close() }
        }
    }

    func restore(_ id: UUID) {
        guard dismissing.remove(id) != nil else { return }
        withAnimation(Self.reduceMotion ? Self.crossFade : Self.expansion) { _ = collapsed.remove(id) }
    }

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
    func windowFrame(of rect: CGRect) -> CGRect? {
        guard let content = window?.contentView else { return nil }
        let local = isFlipped ? rect : rect.offsetBy(dx: 0, dy: bounds.height - rect.maxY - rect.minY)
        let frame = convert(local, to: nil)
        return CGRect(x: frame.minX, y: content.bounds.height - frame.maxY, width: frame.width, height: frame.height)
    }

    var pointerLocation: CGPoint? {
        guard let window else { return nil }
        let point = convert(window.mouseLocationOutsideOfEventStream, from: nil)
        guard bounds.contains(point) else { return nil }
        return CGPoint(x: point.x, y: isFlipped ? point.y : bounds.height - point.y)
    }
}

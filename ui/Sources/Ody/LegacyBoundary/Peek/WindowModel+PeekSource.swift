import AppKit
import ODK
import SwiftUI

extension WindowModel {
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

    func peekDismissalSource(to opener: (any Page)?) -> PeekSource? {
        guard let view = opener?.view ?? window?.contentView else { return nil }
        return PeekSource(around: CGPoint(x: view.bounds.midX, y: view.bounds.midY), in: view)
    }
}

extension NSImage {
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

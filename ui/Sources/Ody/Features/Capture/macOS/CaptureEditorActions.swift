import OdyDomain
import SwiftUI

struct CaptureEditorActions: View {
    enum Feedback: Equatable {
        case copied, copyFailed, saved, renderFailed

        var text: String {
            switch self {
            case .copied: "Copied"
            case .copyFailed: "Couldn’t copy capture"
            case .saved: "Saved to Library"
            case .renderFailed: "Couldn’t render capture"
            }
        }
    }

    static let compactWidth: CGFloat = 158
    static let titledWidth: CGFloat = 410
    static let height: CGFloat = 44

    static func frame(in size: CGSize, over capture: CGRect, avoiding handles: [CGPoint] = []) -> CGRect {
        let end = min(size.width - 4, max(capture.maxX - 12, 4 + titledWidth))
        let width = end - 4 >= titledWidth ? titledWidth : compactWidth
        let high = CGRect(
            x: end - width, y: max(4, min(capture.minY + 12, capture.maxY - 104)), width: width, height: height)
        guard handles.contains(where: high.insetBy(dx: -10, dy: -10).contains) else { return high }
        return high.offsetBy(dx: 0, dy: max(0, min(size.height - 4, capture.maxY - 12) - height - high.minY))
    }

    let palette: WindowTheme.PrimaryColorPalette
    let isSaved: Bool
    let feedback: Feedback?
    let cancel: () -> Void
    let copy: () -> Void
    let save: () -> Void
    let done: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            bar(titled: true)
            bar(titled: false)
        }
    }

    private func bar(titled: Bool) -> some View {
        HStack(spacing: 2) {
            button("Cancel", symbol: "xmark", titled: titled, action: cancel)
            button(
                feedback == .copied ? "Copied" : feedback == .copyFailed ? "Failed" : "Copy",
                symbol: feedback == .copied
                    ? "checkmark" : feedback == .copyFailed ? "exclamationmark.triangle" : "doc.on.doc",
                titled: titled, widest: "Copied", action: copy)
            button(
                feedback == .saved
                    ? Feedback.saved.text
                    : feedback == .renderFailed ? "Failed" : isSaved ? "Update in Library" : "Save to Library",
                symbol: feedback == .saved
                    ? "checkmark.circle.fill"
                    : feedback == .renderFailed
                        ? "exclamationmark.triangle" : isSaved ? "arrow.triangle.2.circlepath" : "tray.and.arrow.down",
                titled: titled, widest: "Update in Library", action: save)
            button("Done", symbol: "checkmark", titled: titled, prominent: true, action: done)
        }
        .captureChip(palette).fixedSize()
    }

    private func button(
        _ title: String, symbol: String, titled: Bool, widest: String? = nil, prominent: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol).font(.system(size: 14, weight: .medium)).frame(width: 18)
                if titled {
                    Text(widest ?? title).hidden().overlay(alignment: .leading) { Text(title).fixedSize() }
                        .font(.system(size: 13, weight: .medium)).lineLimit(1)
                }
            }
            .padding(.horizontal, titled ? 9 : 0).frame(minWidth: 36, minHeight: 36)
            .background(prominent ? palette.captureActive : .clear, in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(title).odyToolTip(title)
    }
}

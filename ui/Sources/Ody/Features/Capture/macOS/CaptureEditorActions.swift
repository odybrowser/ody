import OdyDomain
import SwiftUI

struct CaptureEditorActions: View {
    enum Feedback: Equatable {
        case copied, copyFailed, saved

        var text: String {
            switch self {
            case .copied: "Copied"
            case .copyFailed: "Couldn’t copy capture"
            case .saved: "Saved to Library"
            }
        }
    }

    static let compactWidth: CGFloat = 158
    static let titledWidth: CGFloat = 410
    static let height: CGFloat = 44
    static let paletteSize = CGSize(width: 192, height: 72)

    static func frame(in size: CGSize, over capture: CGRect) -> CGRect {
        let end = min(size.width - 4, max(capture.maxX - 12, 4 + titledWidth))
        let width = end - 4 >= titledWidth ? titledWidth : compactWidth
        return CGRect(
            x: end - width, y: max(4, min(capture.minY + 12, capture.maxY - 104)), width: width, height: height)
    }

    static func clear(_ palette: CGPoint, of bar: CGRect) -> CGPoint {
        let frame = CGRect(
            x: palette.x - paletteSize.width / 2, y: palette.y - paletteSize.height / 2,
            width: paletteSize.width, height: paletteSize.height)
        guard frame.intersects(bar.insetBy(dx: -4, dy: -4)) else { return palette }
        return CGPoint(x: palette.x, y: bar.maxY + 4 + paletteSize.height / 2)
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
                feedback == .saved ? Feedback.saved.text : isSaved ? "Update in Library" : "Save to Library",
                symbol: feedback == .saved
                    ? "checkmark.circle.fill" : isSaved ? "arrow.triangle.2.circlepath" : "tray.and.arrow.down",
                titled: titled, widest: "Update in Library", action: save)
            button("Done", symbol: "checkmark", titled: titled, prominent: true, action: done)
        }
        .foregroundStyle(palette.tintedLight.color).padding(4)
        .background(palette.shadedDark.opacity(0.15).over(.black).color, in: RoundedRectangle(cornerRadius: 8))
        .fixedSize()
    }

    private func button(
        _ title: String, symbol: String, titled: Bool, widest: String? = nil, prominent: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        let active = palette.midTone.opacity(0.53).over(palette.shadedDark).opacity(0.69).over(.black).color
        return Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol).font(.system(size: 14, weight: .medium)).frame(width: 18)
                if titled {
                    Text(widest ?? title).hidden().overlay(alignment: .leading) { Text(title).fixedSize() }
                        .font(.system(size: 13, weight: .medium)).lineLimit(1)
                }
            }
            .padding(.horizontal, titled ? 9 : 0).frame(minWidth: 36, minHeight: 36)
            .background(prominent ? active : .clear, in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(title).odyToolTip(title)
    }
}

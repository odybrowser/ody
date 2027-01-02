import OdyCapture
import OdyDomain
import SwiftUI

struct CaptureToolStrip: View {
    let model: CaptureEditorModel
    let palette: WindowTheme.PrimaryColorPalette
    let importImage: () -> Void
    @State private var listing = false

    static func origin(
        of strip: CGSize, in container: CGSize, over capture: CGRect, clearOf bar: CGRect, avoiding handles: [CGPoint]
    ) -> CGPoint {
        let x = max(4, min(capture.minX + 12, container.width - strip.width - 4))
        let low = CGPoint(x: x, y: min(container.height - strip.height - 4, capture.maxY - strip.height - 12))
        let high = CGPoint(x: x, y: max(4, capture.minY + 12))
        let isClear = { (origin: CGPoint) in
            let frame = CGRect(origin: origin, size: strip)
            return !frame.intersects(bar.insetBy(dx: -4, dy: -4))
                && !handles.contains(where: frame.insetBy(dx: -10, dy: -10).contains)
        }
        if isClear(low) { return low }
        if isClear(high) { return high }
        return CGPoint(x: x, y: bar.midY < container.height / 2 ? bar.maxY + 4 : bar.minY - strip.height - 4)
    }

    var body: some View {
        let settings = model.editing.context == nil ? nil : CaptureMarkSettings(model: model, palette: palette)
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 2) {
                tools(compact: false)
                if let settings {
                    CaptureStripDivider()
                    settings
                }
            }
            .captureChip(palette)
            rows(settings, compact: false)
            rows(settings, compact: true)
            rows(settings, compact: true, scrolls: true)
        }
        .environment(\.colorScheme, .dark)
    }

    private func rows(_ settings: CaptureMarkSettings?, compact: Bool, scrolls: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if let settings {
                if scrolls {
                    ScrollView(.horizontal, showsIndicators: false) { settings }.captureChip(palette)
                } else {
                    settings.captureChip(palette)
                }
            }
            HStack(spacing: 2) { tools(compact: compact) }.captureChip(palette)
        }
    }

    @ViewBuilder
    private func tools(compact: Bool) -> some View {
        let active = model.editing.tool
        let shows = { (tool: CaptureTool) in !compact || CaptureTool.essential.contains(tool) || tool == active }
        let groups = CaptureTool.groups.map { $0.filter(shows) }.filter { !$0.isEmpty }
        ForEach(groups.indices, id: \.self) { index in
            if index > 0 { CaptureStripDivider() }
            ForEach(groups[index], id: \.self) { tool in
                CaptureStripButton(
                    title: tool.rawValue, symbol: tool.symbol, isActive: active == tool, palette: palette
                ) { choose(tool) }
                if tool == .select { list }
            }
        }
        if compact {
            Menu {
                ForEach(CaptureTool.allCases.filter { !shows($0) }, id: \.self) { tool in
                    Button {
                        choose(tool)
                    } label: {
                        Label(tool.rawValue, systemImage: tool.symbol)
                    }
                }
            } label: {
                Image(systemName: "ellipsis")
            }
            .captureMenu().accessibilityLabel("More Tools").odyToolTip("More Tools")
        }
    }

    private var list: some View {
        CaptureStripButton(title: "Marks", symbol: "chevron.down", width: 16, palette: palette) { listing = true }
            .disabled(model.editing.document.marks.isEmpty)
            .opacity(model.editing.document.marks.isEmpty ? 0.35 : 1)
            .popover(isPresented: $listing, arrowEdge: .top) {
                CaptureSelectionList(model: model) { listing = false }
            }
    }

    private func choose(_ tool: CaptureTool) {
        model.edit { $0.choose(tool) }
        if tool == .image { importImage() }
    }
}

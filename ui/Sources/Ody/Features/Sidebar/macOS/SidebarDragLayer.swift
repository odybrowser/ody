import OdyApplication
import OdyDomain
import SwiftUI

extension EnvironmentValues {
    @Entry var sidebarDrag: SidebarDrag?
}

extension View {
    func sidebarDragFrame(_ report: @escaping (CGRect) -> Void) -> some View {
        onGeometryChange(for: CGRect.self) {
            $0.frame(in: .named(SidebarDrag.space))
        } action: {
            report($0)
        }
    }
}

struct SidebarDragLayer: View {
    let chrome: any SidebarRowChrome
    let drag: SidebarDrag

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let line = drag.lineRect {
                SidebarDropLine()
                    .frame(width: line.width, height: line.height)
                    .offset(x: line.minX, y: line.minY)
            }
            if let grab = drag.grab, let space = drag.originSpace {
                if drag.stack.isEmpty {
                    SidebarDragPreview(
                        chrome: chrome, drag: drag, item: grab.lead, space: space, morph: drag.morph,
                        card: drag.pageCard)
                } else {
                    let shown = Array(drag.stack.prefix(3).enumerated())
                    ForEach(shown.reversed(), id: \.element) { depth, item in
                        SidebarDragPreview(
                            chrome: chrome, drag: drag, item: item, space: space, morph: drag.morph,
                            depth: CGFloat(depth), count: depth == 0 ? drag.stack.count : nil)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .allowsHitTesting(false)
    }
}

private struct SidebarDropLine: View {
    @Environment(\.theme) private var theme

    var body: some View {
        ZStack(alignment: .leading) {
            Rectangle().fill(theme.maxContrast).frame(height: 2).padding(.leading, 6)
            Circle().strokeBorder(theme.maxContrast, lineWidth: 2).frame(width: 8, height: 8)
        }
    }
}

struct SidebarLinkDrop: DropDelegate {
    let drag: SidebarDrag

    func validateDrop(info: DropInfo) -> Bool { info.hasItemsConforming(to: [.url]) }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        drag.updateLink(at: info.location)
        return DropProposal(operation: drag.target == nil ? .forbidden : .copy)
    }

    func dropExited(info: DropInfo) { drag.endLink() }

    func performDrop(info: DropInfo) -> Bool {
        guard let target = drag.endLink(), let provider = info.itemProviders(for: [.url]).first else { return false }
        let sidebar = drag.sidebar
        _ = provider.loadObject(ofClass: URL.self) { url, _ in
            guard let url else { return }
            Task { @MainActor in _ = sidebar.open(url, at: target.placement) }
        }
        return true
    }
}

enum TabReorderingHaptics {
    static let key = "tabReorderingHapticsDisabled"

    static var isDisabled: Bool { UserDefaults.standard.bool(forKey: key) }
}

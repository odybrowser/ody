import OdyIdentity
import SwiftUI

extension View {
    @ViewBuilder
    func tabPreviewAnchor(
        chrome: any SidebarRowChrome, layout: WindowLayoutController, content: ContentID, hovering: Bool,
        eligible: Bool
    ) -> some View {
        if chrome.previews(content, eligible: eligible) {
            modifier(
                SidebarPreviewAnchor(
                    layout: layout, id: content.rawValue, hovering: hovering,
                    enabled: eligible && layout.allowsTabPreview))
        } else {
            self
        }
    }
}

import ODK
import OdyApplication
import OdyDomain
import OdyIdentity
import SwiftUI

struct WindowOverlays: ViewModifier {
    let scope: WindowScope
    let layout: WindowLayoutController
    let theme: WindowTheme
    let locked: Bool
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Self.Content) -> some View {
        let features = scope.features
        let requests = scope.app.features.requests
        content
            .overlay(alignment: .topLeading) {
                if let preview = layout.sidebarPreview {
                    if scope.app.features.accounts.preferences.folders,
                        let folder = scope.records.folder(FolderID(preview.id))
                    {
                        WindowFolderPreview(scope: scope, layout: layout, folder: folder, anchor: preview.anchor)
                    } else {
                        SidebarPreviewOverlay(
                            previews: features.previews, layout: layout, tab: preview.id, anchor: preview.anchor)
                    }
                }
            }
            .windowToast(of: features.toasts)
            .overlay {
                if let bar = features.commandBar.bar {
                    CommandBarView(
                        controller: features.commandBar, surroundings: CommandBarSurroundings(scope), bar: bar,
                        themeFocus: theme.semanticColorPalette[colorScheme].focus.color,
                        sidebarWidth: locked
                            ? layout.sidebarWidth
                            : layout.sidebarPresentation == .floating
                                ? layout.sidebarWidth + WindowLayoutController.floatingInset : 0
                    )
                    .id(ObjectIdentifier(bar))
                }
            }
            .overlay {
                if let dialog = features.shownDialog {
                    DialogView(requests: requests, dialog: dialog).id(ObjectIdentifier(dialog))
                }
            }
            .overlay {
                if let request = features.shownExtensionRequest {
                    ExtensionRequestView(requests: requests, request: request).id(ObjectIdentifier(request))
                }
            }
            .onChange(of: scope.selection.current) { layout.dismissSidebarPreview() }
            .onChange(of: scope.selection.shownSpace) { layout.dismissSidebarPreview() }
            .onChange(of: scope.shownProfile) { layout.dismissSidebarPreview() }
            .onChange(of: scope.pages.shown?.id) { features.focus.request(.selection) }
            .onChange(of: features.shownDialog == nil && features.shownExtensionRequest == nil) { _, none in
                if none { features.focus.request(.overlayDismissed) }
            }
    }
}

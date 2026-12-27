import ODK
import OdyApplication
import OdyIdentity
import SwiftUI

extension WindowFeatures {
    var waitingPermissionRequest: PagePermissionRequest? {
        permissionPrompt.waiting(on: chrome.frontPage.map { PageID($0.id) })
    }

    var promptedPermissionRequest: PagePermissionRequest? {
        permissionPrompt.shown(on: chrome.frontPage.map { PageID($0.id) })
    }

    func permissionPromptShown(inPeekToolbar: Bool) -> Binding<Bool> {
        Binding(
            get: {
                self.waitingPermissionRequest != nil && (self.chrome.hasPeek && PageToolbar.isShown) == inPeekToolbar
            },
            set: { shown in
                if !shown, let request = self.waitingPermissionRequest {
                    self.permissionPrompt.respond(to: request, with: .dismiss)
                }
            })
    }
}

struct PermissionPromptPopover: ViewModifier {
    let features: WindowFeatures
    let inPeekToolbar: Bool

    func body(content: Self.Content) -> some View {
        content.popover(isPresented: features.permissionPromptShown(inPeekToolbar: inPeekToolbar), arrowEdge: .bottom) {
            if let request = features.promptedPermissionRequest {
                PermissionRequestView(prompt: features.permissionPrompt, theme: features.chrome.theme, request: request)
            }
        }
    }
}

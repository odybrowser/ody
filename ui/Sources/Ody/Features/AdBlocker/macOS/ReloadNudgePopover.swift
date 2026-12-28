import SwiftUI

extension WindowFeatures {
    var reloadNudgeShown: Binding<Bool> {
        Binding(
            get: { self.reloadNudge.popover != nil },
            set: { shown in if !shown { self.reloadNudge.dismissed() } })
    }
}

struct ReloadNudgePopover: ViewModifier {
    let features: WindowFeatures

    func body(content: Self.Content) -> some View {
        content.popover(isPresented: features.reloadNudgeShown, arrowEdge: .bottom) {
            if let popover = features.reloadNudge.popover {
                ReloadNudgeView(controller: features.reloadNudge, popover: popover)
            }
        }
    }
}

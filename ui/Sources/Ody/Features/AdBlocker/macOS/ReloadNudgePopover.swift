import SwiftUI

extension WindowFeatures {
    var reloadNudgeShown: Binding<Bool> {
        Binding(
            get: { self.reloadNudge.name != nil },
            set: { shown in if !shown { self.reloadNudge.dismissed() } })
    }
}

struct ReloadNudgePopover: ViewModifier {
    let features: WindowFeatures

    func body(content: Self.Content) -> some View {
        content.popover(isPresented: features.reloadNudgeShown, arrowEdge: .bottom) {
            if let name = features.reloadNudge.name {
                ReloadNudgeView(controller: features.reloadNudge, name: name)
            }
        }
    }
}

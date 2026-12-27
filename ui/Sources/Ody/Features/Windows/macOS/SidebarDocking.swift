import SwiftUI

struct SidebarDocking<Content: View>: View, Animatable {
    private let locked: Bool
    private let content: (_ isPanel: Bool) -> Content
    var animatableData: CGFloat

    init(locked: Bool, @ViewBuilder content: @escaping (_ isPanel: Bool) -> Content) {
        self.locked = locked
        self.content = content
        animatableData = locked ? 1 : 0
    }

    var body: some View { content(!locked || animatableData < 1) }
}

struct SidebarHomeTransition: ViewModifier {
    let progress: CGFloat

    func body(content: Content) -> some View {
        let scale = 1 - 0.1 * progress
        content
            .scaleEffect(scale)
            .offset(x: 26 * progress * scale)
            .opacity(max(0, 1 - 2 * progress))
    }
}

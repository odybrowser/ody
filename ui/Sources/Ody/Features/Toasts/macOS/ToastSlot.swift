import ODK
import OdyApplication
import SwiftUI

extension View {
    func toast(of toasts: ToastCenter, on page: (any Page)?, isContentCard: Bool = false) -> some View {
        let pageLocation = page.map { Toast.Location.windowContent($0.id) }
        let locations = [pageLocation, isContentCard ? .contentCard : nil].compactMap(\.self)
        return overlay(alignment: .topTrailing) { ToastSlot(toasts: toasts, locations: locations, inset: 8) }
            .modifier(PageNotices(toasts: toasts, page: page))
    }

    func windowToast(of toasts: ToastCenter) -> some View {
        overlay(alignment: .topTrailing) { ToastSlot(toasts: toasts, locations: [.window], inset: 4) }
    }
}

private struct ToastSlot: View {
    let toasts: ToastCenter
    let locations: [Toast.Location]
    let inset: CGFloat
    @Environment(\.windowColorScheme) private var scheme

    var body: some View {
        ZStack {
            if let toast = toasts.toast, locations.contains(toast.location) {
                ToastView(toast: toast, background: (toasts.host?.theme ?? .default).background[scheme]) {
                    toasts.editShortcut(of: toast)
                } onSave: {
                    toasts.host?.save($0)
                }
                .onTapGesture { toasts.pressed(toast) }
                .onHover { toasts.isHovered = $0 }
                .id(toast.id)
                .transition(.scale(scale: 0.001, anchor: UnitPoint(x: 0.5, y: 0.1)).combined(with: .opacity))
            }
        }
        .padding([.top, .trailing], inset)
        .animation(ToastView.animation, value: toasts.toast?.id)
    }
}

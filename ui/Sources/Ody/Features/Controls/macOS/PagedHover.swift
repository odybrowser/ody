import SwiftUI

extension EnvironmentValues {
    @Entry var holdsHover = false
}

extension View {
    func onPagedHover(perform action: @escaping (Bool) -> Void) -> some View {
        modifier(PagedHover(action: action))
    }
}

private struct PagedHover: ViewModifier {
    let action: (Bool) -> Void
    @Environment(\.holdsHover) private var holdsHover
    @State private var inside = false
    @State private var lit = false

    func body(content: Content) -> some View {
        content
            .onHover { inside = $0 }
            .onChange(of: holdsHover ? lit : inside) {
                lit = $1
                action($1)
            }
    }
}

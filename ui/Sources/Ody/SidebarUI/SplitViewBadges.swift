import SwiftUI

struct SplitViewMoveMenu: View {
    let model: WindowModel
    let splitID: UUID

    var body: some View {
        Menu("Move to") {
            ForEach(model.state.spaces) { space in
                Button(space.name) { model.moveItem(splitID, toSpace: space.id) }
                    .disabled(!model.canMoveItem(splitID, toSpace: space.id))
            }
            Divider()
            Button("New Space…") { model.beginSpaceCreation(after: model.selectedSpaceID, moving: [splitID]) }
        }
    }
}

struct SplitViewCountBadge: View {
    let model: WindowModel
    let count: Int
    @Environment(\.windowColorScheme) private var colorScheme

    var body: some View {
        Text("\(count)")
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 16, height: 16)
            .background(model.splitViewFocusColor(dark: colorScheme == .dark), in: RoundedRectangle(cornerRadius: 4))
    }
}

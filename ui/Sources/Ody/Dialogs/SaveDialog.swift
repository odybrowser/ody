import SwiftUI

/// The layout Arc's save sheets share: an icon tile, a title, a line under it, and Save beside a cancel. The colours
/// are Arc's in dark; in light the icon tile is Ody's own, Arc's light sheets weren't captured.
struct SaveDialog: View {
    let symbol: String
    let symbolLabel: String
    let title: LocalizedStringKey
    let message: LocalizedStringKey
    let cancelTitle: String
    var auxiliary: (title: String, action: () -> Void)?
    let respond: (_ save: Bool) -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let dark = colorScheme == .dark
        let fill = dark ? Color(red: 0.19, green: 0.18, blue: 0.39) : nil
        let border = dark ? Color(red: 0.39, green: 0.38, blue: 0.68) : nil
        VStack(alignment: .leading, spacing: 0) {
            Image(systemName: symbol)
                .font(.system(size: 28))
                .foregroundStyle(DialogColor.title)
                .frame(width: 62, height: 62)
                .background(
                    dark ? Color(red: 0.22, green: 0.24, blue: 0.35) : DialogColor.hint,
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
                .accessibilityLabel(symbolLabel)
            DialogText(title: title, message: message, spacing: 16)
                .padding(.top, 17)
            HStack(spacing: 8) {
                if let auxiliary {
                    DialogButtonView(
                        title: auxiliary.title, kind: .auxiliary, fillColor: fill, borderColor: border,
                        action: auxiliary.action)
                }
                Spacer()
                DialogButtonView(title: cancelTitle, kind: .cancel, fillColor: fill, borderColor: border) {
                    respond(false)
                }
                DialogButtonView(
                    title: "Save", kind: .primary, fillColor: dark ? Color(red: 0.2, green: 0.22, blue: 0.98) : nil
                ) { respond(true) }
            }
            .padding(.top, 37)
            .padding(.leading, -10)
        }
        .padding(.leading, 38)
        .padding(.trailing, 28)
        .padding(.top, 38)
        .padding(.bottom, 27)
        .frame(width: 450)
        .background(DialogColor.sheet)
    }
}

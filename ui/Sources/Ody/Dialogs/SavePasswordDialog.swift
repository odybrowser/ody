import DevKit
import SwiftUI

/// Arc's save password sheet: its three buttons are the engine request's three answers. The colours are Arc's in
/// dark; in light the icon tile is Ody's own, Arc's light sheet wasn't captured.
struct SavePasswordDialog: View {
    let host: String?
    let offersNever: Bool
    let respond: (PagePasswordSaveRequest.Response) -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let dark = colorScheme == .dark
        let fill = dark ? Color(red: 0.19, green: 0.18, blue: 0.39) : nil
        let border = dark ? Color(red: 0.39, green: 0.38, blue: 0.68) : nil
        VStack(alignment: .leading, spacing: 0) {
            Image(systemName: "key.fill")
                .font(.system(size: 28))
                .foregroundStyle(DialogColor.title)
                .frame(width: 62, height: 62)
                .background(
                    dark ? Color(red: 0.22, green: 0.24, blue: 0.35) : DialogColor.hint,
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
                .accessibilityLabel("Passwords")
            DialogText(
                title: host.map { "Save password for \($0)?" } ?? "Save this password?",
                message: "That way, it’ll be auto-filled next time",
                spacing: 16
            )
            .padding(.top, 17)
            HStack(spacing: 8) {
                if offersNever {
                    DialogButtonView(
                        title: "Never on this site", kind: .auxiliary, fillColor: fill, borderColor: border
                    ) { respond(.neverAskAgain) }
                }
                Spacer()
                DialogButtonView(title: "No", kind: .cancel, fillColor: fill, borderColor: border) {
                    respond(.cancel)
                }
                DialogButtonView(
                    title: "Save", kind: .primary, fillColor: dark ? Color(red: 0.2, green: 0.22, blue: 0.98) : nil
                ) { respond(.save) }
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

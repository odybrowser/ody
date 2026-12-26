import AppKit
import SwiftUI

@MainActor
enum SpaceDeletion {
    static func confirm(named name: String, asking: Bool, on window: NSWindow?, delete: @escaping () -> Void) {
        guard asking, let window else { return delete() }
        DialogSheet.present(on: window) { dismiss in
            DeleteSpaceDialog(name: name, cancel: dismiss) {
                dismiss()
                delete()
            }
        }
    }
}

private struct DeleteSpaceDialog: View {
    let name: String
    let cancel: () -> Void
    let delete: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let dark = colorScheme == .dark
        VStack(alignment: .leading, spacing: 0) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 62, height: 62).accessibilityHidden(
                true)
            DialogText(
                title: "Delete your “\(name)” Space?", message: "This will archive all the tabs and folders inside it."
            )
            .padding(.top, 17)
            .padding(.trailing, 10)
            HStack(spacing: 8) {
                Spacer()
                DialogButtonView(
                    title: "Cancel", kind: .cancel,
                    fillColor: dark ? Color(red: 0.19, green: 0.19, blue: 0.37) : nil,
                    borderColor: dark ? Color(red: 0.37, green: 0.36, blue: 0.64) : nil, action: cancel)
                DialogButtonView(
                    title: "Delete", kind: .destructive,
                    fillColor: dark ? Color(red: 0.96, green: 0.23, blue: 0.10) : nil, action: delete)
            }
            .padding(.top, 36)
        }
        .padding(.leading, 38)
        .padding(.trailing, 28)
        .padding(.top, 37)
        .padding(.bottom, 27)
        .frame(width: 450)
        .background(DialogColor.sheet)
    }
}

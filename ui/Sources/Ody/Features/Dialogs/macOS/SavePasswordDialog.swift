import ODK
import SwiftUI

struct SavePasswordDialog: View {
    let host: String?
    let offersNever: Bool
    let respond: (PagePasswordSaveRequest.Response) -> Void

    var body: some View {
        SaveDialog(
            symbol: "key.fill", symbolLabel: "Passwords",
            title: host.map { "Save password for \($0)?" } ?? "Save this password?",
            message: "That way, it’ll be auto-filled next time", cancelTitle: "No",
            auxiliary: offersNever ? ("Never on this site", { respond(.neverAskAgain) }) : nil
        ) { respond($0 ? .save : .cancel) }
    }
}

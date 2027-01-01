import AppKit
import OdyLiveFolders
import SwiftUI

@MainActor
enum FeedAddressPrompt {
    static func present(on window: NSWindow, replacing address: URL? = nil, then use: @escaping (URL) -> Void) {
        DialogSheet.present(on: window) { dismiss in
            TextInputDialog(
                title: address == nil ? "New RSS Feed…" : "Edit Feed URL…",
                message: "Enter the address of an RSS or Atom feed.", text: address?.absoluteString ?? "",
                placeholder: "https://example.com/feed.xml", confirmTitle: address == nil ? "Create" : "Save",
                isValidWhenEmpty: false, accepts: { FeedAddress.typed($0) != nil }
            ) { text in
                dismiss()
                if let typed = FeedAddress.typed(text) { use(typed) }
            } onCancel: {
                dismiss()
            }
        }
    }
}

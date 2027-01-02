import AppKit
import OdyApplication
import OdyCapture
import SwiftUI

struct MediaActions: View {
    let library: LibraryViewModel
    let item: MediaItem
    var inFlyout = false

    var body: some View {
        Button(item.isMovie ? "Copy Video" : "Copy Image") {
            let object: NSPasteboardWriting?
            if item.isMovie { object = item.file as NSURL } else { object = NSImage(contentsOf: item.file) }
            if let object { NSPasteboard.general.clearContents(); NSPasteboard.general.writeObjects([object]) }
        }
        Divider()
        Button("Send via iMessage") { NSSharingService(named: .composeMessage)?.perform(withItems: [item.file]) }
        Button("AirDrop") { NSSharingService(named: .sendViaAirDrop)?.perform(withItems: [item.file]) }
        Divider()
        if library.captures.editable.contains(item.file) {
            Button(CaptureProjectPrompt.editTitle) { library.perform(.editCapture(item)) }
            Button(CaptureProjectPrompt.removeTitle) { library.perform(.removeEditableCopy(item)) }
            Divider()
        }
        if inFlyout {
            if let source = item.sourceURL {
                Button("Open Source URL") { library.perform(.window(.openSource(source))) }
                Button("Copy Source URL") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.writeObjects([source as NSURL])
                    NSPasteboard.general.setString(source.absoluteString, forType: .string)
                }
                Divider()
            }
            Button("Delete") { library.perform(.deleteCapture(item)) }
        } else {
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([item.file]) }
            Divider()
            Button("Hide from Ody") { library.perform(.hideMedia(item)) }
        }
    }
}

import AppKit
import OdyApplication
import SwiftUI

struct PageHostView: NSViewRepresentable {
    let view: NSView
    var request: PageHostRequest?
    var isWanted: () -> Bool = { true }
    var attached: () -> Void = {}
    @Environment(\.pageHosts) private var hosts

    func makeNSView(context: Context) -> PageHostContainer { PageHostContainer() }

    func updateNSView(_ container: PageHostContainer, context: Context) {
        container.isWanted = isWanted
        container.attached = attached
        container.show(view, as: request, in: hosts?.ledger)
    }

    static func dismantleNSView(_ container: PageHostContainer, coordinator: ()) {
        container.release()
    }
}

extension EnvironmentValues {
    @Entry var pageHosts: PageHosts?
}

import ODK
import OdyApplication
import OdyIdentity
import SwiftUI

struct PageContentView: View {
    let page: any Page
    var request: PageHostRequest?
    var treatment = StatusTextTreatment.regular
    var isWanted: () -> Bool = { true }
    var attached: () -> Void = {}
    @State private var statusText = StatusTextController()
    @Environment(\.pageHosts) private var hosts

    var body: some View {
        let id = PageID(page.id)
        WebContentSplitView(page: page) {
            if page.crash != nil {
                CrashedPageView(page: page)
            } else {
                PageHostView(
                    view: page.view, request: request ?? PageHostRequest(page: id), isWanted: isWanted,
                    attached: attached
                )
                .overlay { ReadinessCover(readiness: hosts?.readiness.readiness(of: id)) }
                .overlay { StatusTextView(controller: statusText) }
            }
        }
        .onChange(of: page.statusText, initial: true) {
            statusText.treatment = treatment
            statusText.container = page.view
            statusText.receive(page.statusText)
        }
        .onChange(of: page.id) {
            statusText.reset()
            statusText.receive(page.statusText)
        }
        .onChange(of: ModifierFlagsObserver.shared.modifierFlags) { statusText.modifierFlags = $1 }
        .onDisappear { statusText.reset() }
    }
}

extension View {
    func pageRootBackground(_ page: any Page) -> some View {
        background {
            if let color = page.rootBackgroundColor { Color(nsColor: color) }
        }
    }
}

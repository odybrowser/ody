import ODK
import OdyApplication
import OdyDomain

@MainActor
final class EnginePage: LivePage {
    let page: any Page
    let id: PageID

    init(_ page: any Page) {
        self.page = page
        id = PageID(page.id)
    }

    func move(to window: WindowID) -> Bool { page.move(toWindow: window.rawValue) }
    func requestClose() { page.close() }
    func release() { page.drop() }
}

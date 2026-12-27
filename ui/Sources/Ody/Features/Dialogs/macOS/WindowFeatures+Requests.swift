import ODK
import OdyApplication
import OdyIdentity

extension WindowFeatures {
    private var requestPages: [PageID] {
        [chrome.hasPeek ? chrome.frontPage : nil, chrome.selectedPage].compactMap { $0.map { PageID($0.id) } }
    }

    var shownDialog: PageDialog? {
        requestPages.lazy.compactMap { self.requests.dialogs.newest(on: $0) }.first
    }

    var shownExtensionRequest: PageExtensionRequest? {
        requestPages.lazy.compactMap { self.requests.extensions.oldest(on: $0) }.first
    }
}

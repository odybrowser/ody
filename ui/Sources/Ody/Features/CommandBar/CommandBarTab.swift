import Foundation
import OdyIdentity

package struct CommandBarTab: Equatable, Sendable {
    package var content: ContentID
    package var savedTitle: String
    package var customTitle: String?
    package var url: URL
    package var spaceName: String?
    package var activeAt: Date?
    package var viewedAt: Date?
    package var isVisible: Bool
    package var saveLevel: Int?
    package var isSplit: Bool

    package init(
        content: ContentID, savedTitle: String, customTitle: String?, url: URL, spaceName: String?, activeAt: Date?,
        viewedAt: Date?, isVisible: Bool, saveLevel: Int?, isSplit: Bool
    ) {
        self.content = content
        self.savedTitle = savedTitle
        self.customTitle = customTitle
        self.url = url
        self.spaceName = spaceName
        self.activeAt = activeAt
        self.viewedAt = viewedAt
        self.isVisible = isVisible
        self.saveLevel = saveLevel
        self.isSplit = isSplit
    }

    package var title: String {
        customTitle ?? (savedTitle.isEmpty ? url.host() ?? ReadableAddress.text(url) : savedTitle)
    }

    package var isInOtherSpace: Bool { spaceName != nil }
}

package struct CommandBarPage: Equatable, Sendable {
    package var url: URL
    package var title: String
    package var content: ContentID?
    package var isCurrent: Bool

    package init(url: URL, title: String, content: ContentID? = nil, isCurrent: Bool = false) {
        self.url = url
        self.title = title
        self.content = content
        self.isCurrent = isCurrent
    }
}

@MainActor
package protocol CommandBarSource: AnyObject {
    var tabs: [CommandBarTab] { get }
    var currentPage: CommandBarPage? { get }
}

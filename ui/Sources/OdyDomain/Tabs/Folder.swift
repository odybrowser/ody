import Foundation
import OdyIdentity

package enum FolderManagement: String, Hashable, Sendable, Codable {
    case gitHubPullRequests, gitHubIssues, feed
}

package struct ManagedFolderChoices: Hashable, Sendable, Codable {
    package var hiddenLinks: Set<URL>
    package var filters: Set<String>?
    package var hiddenRepositories: Set<String>?
    package var fetchMinutes: Int?
    package var includesDrafts: Bool?
    package var feedAddress: URL?
    package var feedTitle: String?
    package var itemLimit: Int?
    package var maxAgeHours: Int?

    package init(
        hiddenLinks: Set<URL> = [], filters: Set<String>? = nil, hiddenRepositories: Set<String>? = nil,
        fetchMinutes: Int? = nil, includesDrafts: Bool? = nil, feedAddress: URL? = nil
    ) {
        self.hiddenLinks = hiddenLinks
        self.filters = filters
        self.hiddenRepositories = hiddenRepositories
        self.fetchMinutes = fetchMinutes
        self.includesDrafts = includesDrafts
        self.feedAddress = feedAddress
    }

    package var isEmpty: Bool {
        hiddenLinks.isEmpty && filters == nil && hiddenRepositories == nil && fetchMinutes == nil
            && includesDrafts == nil && feedAddress == nil && feedTitle == nil && itemLimit == nil
            && maxAgeHours == nil
    }
}

package struct Folder: Identifiable, Hashable, Sendable, Codable {
    package static let depthLimit = 7

    package let id: FolderID
    package var title: String
    package var icon: String?
    package var management: FolderManagement?
    package var choices: ManagedFolderChoices?

    package init(
        id: FolderID, title: String = "", icon: String? = nil, management: FolderManagement? = nil,
        choices: ManagedFolderChoices? = nil
    ) {
        self.id = id
        self.title = title
        self.icon = icon
        self.management = management
        self.choices = choices
    }

    package var isManaged: Bool { management != nil }
}

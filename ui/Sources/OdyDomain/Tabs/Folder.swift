package enum FolderManagement: String, Hashable, Sendable, Codable {
    case gitHubPullRequests
}

package struct Folder: Identifiable, Hashable, Sendable, Codable {
    package static let depthLimit = 7

    package let id: FolderID
    package var title: String
    package var icon: String?
    package var management: FolderManagement?

    package init(id: FolderID, title: String = "", icon: String? = nil, management: FolderManagement? = nil) {
        self.id = id
        self.title = title
        self.icon = icon
        self.management = management
    }

    package var isManaged: Bool { management != nil }
}

import Foundation

/// A browser to import from whose app is installed, as ADK's `ImportSource`.
public struct ImportSource: Identifiable, Hashable, Sendable {
    /// By ArcCore's importer types.
    public enum Browser: Int, Codable, Sendable {
        case chrome = 1
        case firefox = 2
        case safari = 3
        case edge = 7
        case brave = 8
        case dia = 14
    }

    /// ArcCore's source id.
    public let id: Int
    public let browser: Browser
    public let app: URL

    public init(id: Int, browser: Browser, app: URL) {
        self.id = id
        self.browser = browser
        self.app = app
    }
}

/// One profile of a source, as ArcCore's `ArcImportSourceProfile`.
public struct ImportSourceProfile: Hashable, Codable, Sendable {
    public let name: String
    /// The account signed in to it, empty when none is.
    public let accountName: String
    public let browser: ImportSource.Browser
    public let path: URL
    /// The categories its folder holds data for.
    public let supportedCategories: ImportCategories

    public init(
        name: String, accountName: String = "", browser: ImportSource.Browser, path: URL,
        supportedCategories: ImportCategories
    ) {
        self.name = name
        self.accountName = accountName
        self.browser = browser
        self.path = path
        self.supportedCategories = supportedCategories
    }
}

/// A bookmark in the engine's store, as ArcCore's `ArcBookmarkTreeNode`. A folder has no `url`.
public struct BookmarkTreeNode: Sendable {
    public let title: String
    public let url: URL?
    public let isFolder: Bool
    public let children: [BookmarkTreeNode]

    public init(title: String, url: URL?, isFolder: Bool, children: [BookmarkTreeNode]) {
        self.title = title
        self.url = url
        self.isFolder = isFolder
        self.children = children
    }
}

/// ArcCore's import items, by the bits its importer takes. The engine keeps 90 days of history, so the older
/// history item ends there.
public struct ImportCategories: OptionSet, Hashable, Codable, Sendable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    /// With their favicons, except Safari's.
    public static let bookmarks = ImportCategories(rawValue: 1 << 1)
    /// What Firefox remembers of form fields, as the engine's autocomplete suggestions.
    public static let autofillFormData = ImportCategories(rawValue: 1 << 6)
    /// The last 30 days.
    public static let recentHistory = ImportCategories(rawValue: 1 << 9)
    public static let notRecentHistory = ImportCategories(rawValue: 1 << 10)
}

/// How a passwords file's import ended, by what the engine's importer reports.
public enum PasswordsImportResult: Int, Sendable {
    case imported
    /// No row brought a login: none is valid, or each has a saved login with another password.
    case nothingImported
    case unreadable
    /// Not a CSV with site, username and password columns.
    case notPasswords
    /// Over the engine's 1000 KB.
    case tooLarge
    /// Over the engine's 3000 rows.
    case tooMany
    /// No password store, or a Profile deleted under the sheet.
    case profileUnavailable
}

public enum ImportEvent: Sendable {
    case categoryStarted(ImportCategories)
    /// With no error, the category is in the profile, and history is on disk.
    case categoryEnded(ImportCategories, error: String?)
    case ended(error: String?)
}

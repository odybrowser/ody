import Observation

/// A profile's extensions as the engine installs and runs them. Observable: the engine's events change `items`.
@MainActor
public protocol Extensions: AnyObject, Observable {
    /// By name; empty until the profile's extension system is ready.
    var items: [BrowserExtension] { get }
    /// Installs JSON Formatter on first Developer Mode entry in this profile.
    func installJSONFormatterIfNeeded()
    func setEnabled(_ enabled: Bool, id: BrowserExtension.ID)
    /// Without asking. The engine's own removal paths ask through the page.
    func uninstall(_ id: BrowserExtension.ID)
}

/// As ADK's `BrowserExtension`.
public struct BrowserExtension: Identifiable, Sendable, Equatable {
    public static let jsonFormatterID = "bcjindcccaagfpapjjmafapmmgkkhgoa"

    public let id: String
    public var name: String
    public var description: String
    public var version: String
    public var isEnabled: Bool
    public var hasAction: Bool
    public var isFromWebStore: Bool

    public init(
        id: String, name: String, description: String = "", version: String = "", isEnabled: Bool = true,
        hasAction: Bool = true, isFromWebStore: Bool = true
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.version = version
        self.isEnabled = isEnabled
        self.hasAction = hasAction
        self.isFromWebStore = isFromWebStore
    }
}

import AppKit

/// A dialog the engine draws itself and the app shows over a page, as ADK's `ArcWebDialog`.
@MainActor
public final class WebDialog {
    public let title: String
    public let accessibleTitle: String
    public let preferredSize: CGSize
    public let minimumSize: CGSize
    /// Draws the dialog. The engine's until `webDialogClosed`; attach it while the dialog is shown.
    public let view: NSView

    public init(title: String, accessibleTitle: String, preferredSize: CGSize, minimumSize: CGSize, view: NSView) {
        self.title = title
        self.accessibleTitle = accessibleTitle
        self.preferredSize = preferredSize
        self.minimumSize = minimumSize
        self.view = view
    }
}

/// What a page asked with `alert`, `confirm`, `prompt` or a `beforeunload` handler.
@MainActor
public final class PageDialog {
    public enum Kind: Equatable {
        case alert
        case confirm
        case prompt(defaultText: String)
        case beforeUnload(isReload: Bool)
    }

    public let kind: Kind
    /// Chrome's line above the message: "host says", empty for `beforeUnload`.
    public let title: String
    public let message: String
    /// From the page's seventh dialog on, as Arc offers it; `suppress` answers the page's later dialogs unasked.
    public let offersSuppression: Bool
    private var reply: ((Bool, String, Bool) -> Void)?

    public init(
        kind: Kind, title: String, message: String, offersSuppression: Bool = false,
        reply: @escaping (_ accepted: Bool, _ text: String, _ suppress: Bool) -> Void
    ) {
        self.kind = kind
        self.title = title
        self.message = message
        self.offersSuppression = offersSuppression
        self.reply = reply
    }

    public func accept(text: String = "", suppress: Bool = false) {
        reply?(true, text, suppress)
        reply = nil
    }

    public func cancel(suppress: Bool = false) {
        reply?(false, "", suppress)
        reply = nil
    }
}

/// The engine's permission request types, as ADK mirrors Chromium's.
public enum PermissionKind: Sendable, Equatable {
    case ambientLogin
    case ar
    case cameraPanTiltZoom
    case camera
    case capturedSurfaceControl
    case clipboard
    case quota
    case fileSystemAccess
    case geolocation
    case handTracking
    case identityProvider
    case idleDetection
    case localFonts
    case localNetwork
    case loopbackNetwork
    case microphone
    case midiSysex
    case multipleDownloads
    case notifications
    case keyboardLock
    case pointerLock
    case protocolHandler
    case sensors
    case storageAccess
    case vr
    case webAppInstallation
    case windowManagement
}

public enum PermissionResponse: Sendable {
    case allow
    case allowThisTime
    case deny
    /// Closed unanswered; nothing is saved for the site.
    case dismiss
}

/// What a page asked for at once: one site, one or more kinds the engine merged, as camera and microphone are.
@MainActor
public final class PagePermissionRequest {
    /// The host as the engine's prompts show it, or an extension's name.
    public let nameOrOrigin: String
    public let nameIsOrigin: Bool
    public let kinds: [PermissionKind]
    private var reply: ((PermissionResponse) -> Void)?

    public init(
        nameOrOrigin: String, nameIsOrigin: Bool = true, kinds: [PermissionKind],
        reply: @escaping (PermissionResponse) -> Void
    ) {
        self.nameOrOrigin = nameOrOrigin
        self.nameIsOrigin = nameIsOrigin
        self.kinds = kinds
        self.reply = reply
    }

    public func respond(_ response: PermissionResponse) {
        reply?(response)
        reply = nil
    }
}

/// As ADK's `WebContentExtensionInstallRequest`, and its like for a removal.
@MainActor
public final class PageExtensionRequest {
    public enum Kind: Sendable {
        case install
        case uninstall
    }

    public let kind: Kind
    public let extensionID: String
    public let name: String
    /// Nil for a removal.
    public let icon: NSImage?
    /// The engine's permission warnings, one line each.
    public let permissions: [String]
    private var reply: ((Bool) -> Void)?

    public init(
        kind: Kind, extensionID: String, name: String, icon: NSImage? = nil, permissions: [String] = [],
        reply: @escaping (Bool) -> Void
    ) {
        self.kind = kind
        self.extensionID = extensionID
        self.name = name
        self.icon = icon
        self.permissions = permissions
        self.reply = reply
    }

    public func respond(_ accepted: Bool) {
        reply?(accepted)
        reply = nil
    }
}

/// As ADK's `ArcLoginCredentialsSaveRequest`.
@MainActor
public final class PagePasswordSaveRequest {
    public enum Response: Sendable {
        case save
        case cancel
        case neverAskAgain
    }

    /// The site has a password for this user name already, so there is no "never" to offer.
    public let isUpdate: Bool
    private var reply: ((Response) -> Void)?

    public init(isUpdate: Bool = false, reply: @escaping (Response) -> Void) {
        self.isUpdate = isUpdate
        self.reply = reply
    }

    public func respond(_ response: Response) {
        let reply = reply
        self.reply = nil
        reply?(response)
    }
}

/// As ADK's `ArcCreditCardInfoSaveRequest` and `ArcAddressEntrySaveRequest`: a save and a cancel, and nothing about
/// the card or the address.
@MainActor
public final class PageAutofillSaveRequest {
    private var reply: ((_ save: Bool) -> Void)?

    public init(reply: @escaping (_ save: Bool) -> Void) {
        self.reply = reply
    }

    public func respond(save: Bool) {
        let reply = reply
        self.reply = nil
        reply?(save)
    }
}

import Foundation

public struct BlockedPopup: Identifiable, Hashable, Sendable {
    public let id: Int32
    public let url: URL?

    public init(id: Int32, url: URL?) {
        self.id = id
        self.url = url
    }
}

@MainActor
public final class PageConfirmation: Identifiable {
    public enum Kind: Int, Sendable {
        case extensionDebugger, incognitoConnection, devToolsFolder
    }

    public enum Answer: Int, Sendable {
        case accept, cancel, dismiss
    }

    public nonisolated let id: UInt64
    public let kind: Kind
    public let message: String
    public let acceptLabel: String?
    public let cancelLabel: String?
    private var reply: ((Answer) -> Void)?

    public init(
        id: UInt64, kind: Kind, message: String, acceptLabel: String?, cancelLabel: String?,
        reply: @escaping (Answer) -> Void
    ) {
        self.id = id
        self.kind = kind
        self.message = message
        self.acceptLabel = acceptLabel
        self.cancelLabel = cancelLabel
        self.reply = reply
    }

    public var isAnswered: Bool { reply == nil }

    public func respond(_ answer: Answer) {
        reply?(answer)
        reply = nil
    }

    public func closed() {
        reply = nil
    }
}

import Foundation

package enum LinkOutcome: Hashable, Sendable {
    case opensNewBackgroundTab, opensNewForegroundTab, opensNewWindow, opensInPeek, opensSplitView, opensLittle
}

package struct LinkModifiers: OptionSet, Hashable, Sendable {
    package let rawValue: Int

    package init(rawValue: Int) {
        self.rawValue = rawValue
    }

    package static let command = LinkModifiers(rawValue: 1)
    package static let shift = LinkModifiers(rawValue: 2)
    package static let option = LinkModifiers(rawValue: 4)
}

package struct LinkExplainedOutcome: Equatable, Sendable {
    package let outcome: LinkOutcome
    package let url: URL

    package var displayValue: String {
        let address = url.absoluteString
        return switch outcome {
        case .opensNewBackgroundTab: "Open \(address) in a new tab"
        case .opensNewForegroundTab: "Open \(address) in a new tab and focus it"
        case .opensNewWindow: "Open \(address) in a new window"
        case .opensInPeek: "Open \(address) in Peek"
        case .opensSplitView: "Open \(address) in Split View"
        case .opensLittle: "Open \(address) in Little Ody"
        }
    }

    package static func makeOnClick(
        _ url: URL, _ flags: LinkModifiers, isLittleEnabled: Bool, isPeekEnabled: Bool
    ) -> Self? {
        let outcome: LinkOutcome? =
            if flags.isSuperset(of: [.command, .shift]) {
                .opensNewForegroundTab
            } else if flags.isSuperset(of: [.command, .option]) {
                isLittleEnabled ? .opensLittle : .opensSplitView
            } else if flags.contains(.shift) {
                isPeekEnabled ? .opensInPeek : .opensNewWindow
            } else if flags.contains(.option) {
                .opensSplitView
            } else if flags.contains(.command) {
                .opensNewBackgroundTab
            } else {
                nil
            }
        return outcome.map { Self(outcome: $0, url: url) }
    }

    package static func makeOnClickInLittle(_ url: URL, _ flags: LinkModifiers) -> Self? {
        if flags.isSuperset(of: [.command, .shift]) { return nil }
        if flags.isSuperset(of: [.command, .option]) { return Self(outcome: .opensLittle, url: url) }
        return flags.contains(.shift) ? Self(outcome: .opensNewWindow, url: url) : nil
    }

    package static func makeOnClickInPeek(_ url: URL, _ flags: LinkModifiers, isLittleEnabled: Bool) -> Self? {
        makeOnClick(url, flags, isLittleEnabled: isLittleEnabled, isPeekEnabled: false)
    }
}

import Foundation

package struct PictureInPictureConfiguration: Sendable {
    package enum CustomAttribute: Sendable {
        case disablePlayButton, disableScrubButton, disableSkipButton, disableCloseButton, activatesWhenInaudible
    }

    package struct SiteConfig: Sendable {
        package var urlRegex: String
        package var customAttributes: Set<CustomAttribute>
    }

    package var pipDisallowList = [
        #"^(?:https?://)?(?:www\.)?app\.slack\.(?:[-a-zA-Z0-9:.]+)"#,
        #"^(?:https?://)?(?:www\.)?meet\.google\.(?:[-a-zA-Z0-9:.]+)"#,
        #"^(?:https?://)?(?:www\.)?teams\.microsoft\.(?:[-a-zA-Z0-9:.]+)"#,
    ]
    package var pipSiteConfigs = [
        SiteConfig(
            urlRegex: #"^(?:https?://)?(?:www\.)?twitch\.(?:[-a-zA-Z0-9:.]+)"#,
            customAttributes: [.disablePlayButton, .disableScrubButton, .disableSkipButton]),
        SiteConfig(
            urlRegex: #"^(?:https?://)?(?:www\.)?meet\.google\.(?:[-a-zA-Z0-9:.]+)"#,
            customAttributes: [.disableCloseButton]),
        SiteConfig(
            urlRegex: #"^(?:https?://)?(?:www\.)?youtube\.(?:[-a-zA-Z0-9:.]+)"#,
            customAttributes: [.activatesWhenInaudible]),
        SiteConfig(
            urlRegex: #"^(?:https?://)?(?:www\.)?open\.spotify\.(?:[-a-zA-Z0-9:.]+)"#,
            customAttributes: [.disableSkipButton, .disableScrubButton]),
        SiteConfig(
            urlRegex: #"^(?:https?://)?(?:www\.)?netflix\.(?:[-a-zA-Z0-9:.]+)"#,
            customAttributes: [.disableSkipButton, .disableScrubButton]),
    ]

    package init() {}

    package func disallows(_ url: URL) -> Bool {
        pipDisallowList.contains { matches($0, url) }
    }

    package func customAttributes(_ url: URL) -> Set<CustomAttribute> {
        pipSiteConfigs.first { matches($0.urlRegex, url) }?.customAttributes ?? []
    }

    package func activatesWhenInaudible(_ url: URL) -> Bool {
        customAttributes(url).contains(.activatesWhenInaudible)
    }

    private func matches(_ regex: String, _ url: URL) -> Bool {
        url.absoluteString.range(of: regex, options: .regularExpression) != nil
    }
}

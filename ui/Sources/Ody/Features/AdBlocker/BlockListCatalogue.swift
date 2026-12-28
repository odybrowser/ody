import Foundation

package enum BlockListCategory: String, CaseIterable, Sendable {
    case generic
    case privacy
    case cookies
    case regional
}

package struct BlockListFeed: Identifiable, Sendable {
    package let id: String
    package let displayName: String
    package let category: BlockListCategory
    package let infoURL: URL
    package let urls: [URL]

    init(
        _ id: String, _ displayName: String, _ category: BlockListCategory, info: String, base: String = "",
        _ files: String...
    ) {
        self.id = id
        self.displayName = displayName
        self.category = category
        infoURL = URL(string: info)!
        urls = files.map { URL(string: base + $0)! }
    }
}

package enum BlockListCatalogue {
    package static let feeds = general + regional

    package static func ids(in categories: Set<BlockListCategory>) -> Set<String> {
        Set(feeds.filter { categories.contains($0.category) }.map(\.id))
    }

    private static let general = [
        BlockListFeed(
            "EasyList", "EasyList", .generic, info: "https://easylist.to/",
            "https://easylist.to/easylist/easylist.txt"),
        BlockListFeed(
            "uBlock", "uBlock - Ads", .generic, info: "https://github.com/uBlockOrigin/uAssets",
            base: "https://ublockorigin.github.io/uAssets/filters/",
            "filters.txt", "filters-general.txt", "filters-2020.txt", "filters-2021.txt", "filters-2022.txt",
            "filters-2023.txt", "filters-2024.txt", "filters-2025.txt", "badware.txt"),
        BlockListFeed(
            "uBlockUnbreak", "uBlock - Unbreak", .generic, info: "https://github.com/uBlockOrigin/uAssets",
            "https://ublockorigin.github.io/uAssets/filters/unbreak.txt"),
        BlockListFeed(
            "EasyPrivacy", "EasyPrivacy", .privacy, info: "https://easylist.to/",
            "https://easylist.to/easylist/easyprivacy.txt"),
        BlockListFeed(
            "uBlockPrivacy", "uBlock - Privacy", .privacy, info: "https://github.com/uBlockOrigin/uAssets",
            base: "https://ublockorigin.github.io/uAssets/filters/",
            "privacy.txt", "resource-abuse.txt"),
        BlockListFeed(
            "CookieMonster", "EasyList - Cookie Notices", .cookies,
            info: "https://github.com/easylist/easylist#fanboy-lists",
            "https://secure.fanboy.co.nz/fanboy-cookiemonster.txt"),
        BlockListFeed(
            "uBlockCookies", "uBlock – Cookie Notices", .cookies,
            info: "https://github.com/AdguardTeam/AdguardFilters#adguard-filters",
            "https://filters.adtidy.org/extension/ublock/filters/18.txt"),
    ]
}

extension BlockListCatalogue {
    static let regional = [
        BlockListFeed(
            "pl", "EasyList - Polska lista", .regional,
            info: "https://github.com/MajkiIT/polish-ads-filter#polish-filters-for-adblock-ublock-origin--adguard",
            base: "https://raw.githubusercontent.com/MajkiIT/polish-ads-filter/master/polish-adblock-filters/",
            "adblock.txt", "adblock_ublock.txt"),
        BlockListFeed(
            "ua", "RU AdList", .regional, info: "https://forums.lanik.us/viewtopic.php?f=102&t=22512",
            base: "https://raw.githubusercontent.com/easylist/ruadlist/master/",
            "advblock/adservers.txt", "advblock/first_level.txt", "advblock/general_block.txt",
            "advblock/general_hide.txt", "advblock/popup.txt", "advblock/specific_antisocial.txt",
            "advblock/specific_block.txt", "advblock/specific_hide.txt", "advblock/specific_special.txt",
            "advblock/thirdparty.txt", "advblock/whitelist.txt", "css-fixes-experimental.txt",
            "js-fixes-experimental.txt", "AWRL-non-sync.txt"),
        BlockListFeed(
            "al", "Adblock List for Albania", .regional, info: "https://github.com/AnXh3L0/blocklist",
            "https://raw.githubusercontent.com/AnXh3L0/blocklist/master/albanian-easylist-addition/Albania.txt"),
        BlockListFeed(
            "bg", "Adblock List for Bulgaria", .regional, info: "https://stanev.org/abp/",
            "https://stanev.org/abp/adblock_bg.txt"),
        BlockListFeed(
            "zn", "AdGuard Chinese (中文)", .regional,
            info: "https://github.com/AdguardTeam/AdguardFilters#adguard-filters",
            "https://filters.adtidy.org/extension/ublock/filters/224.txt"),
        BlockListFeed(
            "cssk", "EasyList Czech and Slovak", .regional,
            info: "https://github.com/tomasko126/easylistczechandslovak",
            base: "https://raw.githubusercontent.com/tomasko126/easylistczechandslovak/master/",
            "filters.txt", "filters_ublock.txt"),
        BlockListFeed(
            "de", "EasyList Germany", .regional, info: "https://forums.lanik.us/viewforum.php?f=90",
            "https://easylist.to/easylistgermany/easylistgermany.txt"),
        BlockListFeed(
            "ee", "Eesti saitidele kohandatud filter (Estonian)", .regional, info: "https://adblock.ee/",
            "https://adblock.ee/list.php"),
        BlockListFeed(
            "ar", "Liste AR", .regional, info: "https://forums.lanik.us/viewforum.php?f=98",
            "https://easylist-downloads.adblockplus.org/Liste_AR.txt"),
        BlockListFeed(
            "espt", "AdGuard Spanish/Portuguese", .regional,
            info: "https://kb.adguard.com/en/general/adguard-ad-filters",
            "https://filters.adtidy.org/extension/ublock/filters/9.txt"),
        BlockListFeed(
            "es", "EasyList Spanish", .regional, info: "https://forums.lanik.us/viewforum.php?f=103",
            "https://easylist-downloads.adblockplus.org/easylistspanish.txt"),
        BlockListFeed(
            "fi", "Adblock List for Finland", .regional,
            info: "https://github.com/finnish-easylist-addition/finnish-easylist-addition",
            base: "https://raw.githubusercontent.com/finnish-easylist-addition/finnish-easylist-addition/gh-pages/",
            "Finland_adb.txt", "Finland_adb_uBO_extras.txt"),
        BlockListFeed(
            "fr", "AdGuard Français", .regional, info: "https://github.com/AdguardTeam/AdguardFilters#adguard-filters",
            "https://filters.adtidy.org/extension/ublock/filters/16.txt"),
        BlockListFeed(
            "gr", "Greek AdBlock Filter", .regional, info: "https://github.com/kargig/greek-adblockplus-filter",
            "https://www.void.gr/kargig/void-gr-filters.txt"),
        BlockListFeed(
            "hr", "Dandelion Sprout's Serbo-Croatian filters", .regional,
            info: "https://github.com/DandelionSprout/adfilt#readme",
            "https://raw.githubusercontent.com/DandelionSprout/adfilt/master/SerboCroatianList.txt"),
        BlockListFeed(
            "hu", "hufilter (Hungarian)", .regional, info: "https://github.com/hufilter/hufilter",
            "https://cdn.jsdelivr.net/gh/hufilter/hufilter@gh-pages/hufilter-ublock.txt"),
        BlockListFeed(
            "ind", "ABPindo (Indonesia/Malaysia)", .regional, info: "https://github.com/ABPindo/indonesianadblockrules",
            "https://raw.githubusercontent.com/ABPindo/indonesianadblockrules/master/subscriptions/abpindo.txt"),
        BlockListFeed(
            "il", "EasyList Hebrew", .regional, info: "https://github.com/easylist/EasyListHebrew",
            base: "https://raw.githubusercontent.com/easylist/EasyListHebrew/master/",
            "EasyListHebrew.txt", "EasyListHebrew-uBO.txt"),
        BlockListFeed(
            "in", "IndianList", .regional, info: "https://github.com/mediumkreation/IndianList",
            "https://easylist-downloads.adblockplus.org/indianlist.txt"),
        BlockListFeed(
            "persian", "PersianBlocker", .regional, info: "https://github.com/MasterKia/PersianBlocker",
            base: "https://raw.githubusercontent.com/MasterKia/PersianBlocker/main/",
            restated: [
                "@@||api.onclick.ir/ifilo/vast.xml^$xhr,domain=ifilo.net":
                    "@@||api.onclick.ir/ifilo/vast.xml^$other,domain=ifilo.net"
            ],
            "PersianBlockerAds.txt", "PersianBlockerTrackers.txt"),
        BlockListFeed(
            "cold", "Icelandic ABP List", .regional, info: "https://github.com/brave/adblock-lists",
            "https://raw.githubusercontent.com/brave/adblock-lists/master/custom/is.txt"),
        BlockListFeed(
            "it", "EasyList Italy", .regional, info: "https://forums.lanik.us/viewforum.php?f=96",
            "https://easylist-downloads.adblockplus.org/easylistitaly.txt"),
        BlockListFeed(
            "jp", "AdGuard Japanese", .regional, info: "https://github.com/AdguardTeam/AdguardFilters#adguard-filters",
            "https://filters.adtidy.org/extension/ublock/filters/7.txt"),
        BlockListFeed(
            "kr", "List-KR (Korean)", .regional, info: "https://github.com/List-KR/List-KR#readme",
            base: "https://cdn.jsdelivr.net/gh/List-KR/List-KR@latest/",
            "filters-share/3rd_domains.txt", "filters-share/1st_domains.txt", "filters-share/general_elemhide.txt",
            "filters-share/general_url.txt", "filters-share/specific_URL.txt", "filters-share/specific_ELEMHIDE.txt",
            "filters-share/removeparam.txt", "filters-share/extended_css_ELEMHIDE.txt",
            "filters-share/extended_css_INJECTION.txt", "filters-share/specific_CSS.txt",
            "filters-share/allowlist.txt", "filters-uBO/specific_ELEMHIDE.txt", "filters-uBO/specific_REDIRECT.txt",
            "filters-uBO/extended_css_ELEMHIDE.txt", "filters-uBO/scriptlets.txt", "filters-uBO/antiadblock.txt",
            "filters-uBO/allowlist.txt", "filters-uBO/specific_CSS.txt"),
        BlockListFeed(
            "lt", "EasyList Lithuania", .regional, info: "https://github.com/EasyList-Lithuania/easylist_lithuania",
            "https://raw.githubusercontent.com/EasyList-Lithuania/easylist_lithuania/master/easylistlithuania.txt"),
        BlockListFeed(
            "lv", "Latvian List", .regional, info: "https://github.com/Latvian-List/adblock-latvian",
            "https://raw.githubusercontent.com/Latvian-List/adblock-latvian/master/lists/latvian-list.txt"),
        BlockListFeed(
            "mk", "Macedonian adBlock Filters", .regional,
            info: "https://github.com/DeepSpaceHarbor/Macedonian-adBlock-Filters",
            "https://raw.githubusercontent.com/DeepSpaceHarbor/Macedonian-adBlock-Filters/master/Filters"),
        BlockListFeed(
            "dk", "AdGuard Dutch", .regional, info: "https://github.com/AdguardTeam/AdguardFilters#adguard-filters",
            "https://filters.adtidy.org/extension/ublock/filters/8.txt"),
        BlockListFeed(
            "nodkice", "Dandelion Sprouts nordiske filtre (Norway/Denmark/Iceland)", .regional,
            info: "https://github.com/DandelionSprout/adfilt",
            base: "https://raw.githubusercontent.com/DandelionSprout/adfilt/master/",
            "NorwegianList.txt", "NorwegianExperimentalList%20alternate%20versions/AntiAdblockEntries.txt",
            "NorwegianExperimentalList%20alternate%20versions/NordicFilters-NotFirefox.txt",
            "NorwegianExperimentalList%20alternate%20versions/NordicFilters-NotBrave.txt",
            "NorwegianExperimentalList%20alternate%20versions/AdditionalGenericEntriesForUBO.txt"),
        BlockListFeed(
            "ro", "Romanian Ad (ROad) Block List Light", .regional, info: "https://github.com/tcptomato/ROad-Block",
            base: "https://raw.githubusercontent.com/tcptomato/ROad-Block/master/",
            "road-block-filters-light.txt", "road-ubo.txt"),
        BlockListFeed(
            "se", "Frellwit's Swedish Filter", .regional,
            info: "https://github.com/lassekongo83/Frellwits-filter-lists",
            "https://raw.githubusercontent.com/lassekongo83/Frellwits-filter-lists/master/Frellwits-Swedish-Filter.txt"),
        BlockListFeed(
            "slovenia", "Slovenian List", .regional, info: "https://github.com/betterwebleon/slovenian-list",
            "https://raw.githubusercontent.com/betterwebleon/slovenian-list/master/filters.txt"),
        BlockListFeed(
            "th", "EasyList Thailand", .regional, info: "https://github.com/easylist-thailand/easylist-thailand",
            base: "https://raw.githubusercontent.com/easylist-thailand/easylist-thailand/master/subscription/",
            "easylist-thailand.txt", "ublock.txt"),
        BlockListFeed(
            "tr", "AdGuard Turkish", .regional, info: "https://github.com/AdguardTeam/AdguardFilters#adguard-filters",
            "https://filters.adtidy.org/extension/ublock/filters/13.txt"),
        BlockListFeed(
            "vn", "ABPVN List (Vietnamese)", .regional, info: "https://abpvn.com/",
            "https://raw.githubusercontent.com/abpvn/abpvn/master/filter/abpvn_ublock.txt"),
    ]
}

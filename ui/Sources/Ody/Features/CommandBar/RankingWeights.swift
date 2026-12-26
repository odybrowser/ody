enum RankingCategory: CaseIterable {
    case match, importance, recency, chromium, save

    var weight: Double {
        switch self {
        case .match: 2
        case .importance: 10
        case .recency, .save: 15
        case .chromium: 25
        }
    }
}

struct RankingWeighting {
    let category: RankingCategory
    let weight: Double
    let lowerIsBetter: Bool
    let defaultValue: Double
}

enum RankingFeature: CaseIterable {
    case urlMatchScore, urlMatchPosition, urlMatchPercentage, titleMatchScore, titleMatchPosition
    case titleMatchPercentage, hotWordsScore, hotWordsPosition, hotWordsPercentage, fuzzySearchConfidence
    case frequencyEver, typedCountEver, mostVisitedRank, siteEngagementScore, globalSiteRank
    case typeTravelCandidateBump, lastNavigated, chromiumRank, chromiumRelevanceScore, saveLevel

    static let archetypeWeight = 35.0

    var weighting: RankingWeighting {
        switch self {
        case .urlMatchScore: RankingWeighting(category: .match, weight: 1, lowerIsBetter: false, defaultValue: 0)
        case .urlMatchPosition: RankingWeighting(category: .match, weight: 1, lowerIsBetter: true, defaultValue: 30)
        case .urlMatchPercentage: RankingWeighting(category: .match, weight: 1, lowerIsBetter: false, defaultValue: 0)
        case .titleMatchScore: RankingWeighting(category: .match, weight: 0.5, lowerIsBetter: false, defaultValue: 0)
        case .titleMatchPosition: RankingWeighting(category: .match, weight: 0.5, lowerIsBetter: true, defaultValue: 30)
        case .titleMatchPercentage:
            RankingWeighting(category: .match, weight: 0.5, lowerIsBetter: false, defaultValue: 0)
        case .hotWordsScore: RankingWeighting(category: .match, weight: 1.5, lowerIsBetter: false, defaultValue: 0)
        case .hotWordsPosition: RankingWeighting(category: .match, weight: 1.5, lowerIsBetter: true, defaultValue: 30)
        case .hotWordsPercentage: RankingWeighting(category: .match, weight: 1.5, lowerIsBetter: false, defaultValue: 0)
        case .fuzzySearchConfidence:
            RankingWeighting(category: .match, weight: 20, lowerIsBetter: false, defaultValue: 0)
        case .frequencyEver: RankingWeighting(category: .importance, weight: 3, lowerIsBetter: false, defaultValue: 0)
        case .typedCountEver: RankingWeighting(category: .importance, weight: 4, lowerIsBetter: false, defaultValue: 0)
        case .mostVisitedRank: RankingWeighting(category: .importance, weight: 2, lowerIsBetter: true, defaultValue: 20)
        case .siteEngagementScore:
            RankingWeighting(category: .importance, weight: 2, lowerIsBetter: false, defaultValue: 0)
        case .globalSiteRank: RankingWeighting(category: .importance, weight: 1, lowerIsBetter: true, defaultValue: 505)
        case .typeTravelCandidateBump:
            RankingWeighting(category: .importance, weight: 1, lowerIsBetter: false, defaultValue: 0)
        case .lastNavigated:
            RankingWeighting(category: .recency, weight: 3, lowerIsBetter: true, defaultValue: 5_184_000)
        case .chromiumRank: RankingWeighting(category: .chromium, weight: 5, lowerIsBetter: true, defaultValue: 11)
        case .chromiumRelevanceScore:
            RankingWeighting(category: .chromium, weight: 3, lowerIsBetter: false, defaultValue: 0)
        case .saveLevel: RankingWeighting(category: .save, weight: 3, lowerIsBetter: true, defaultValue: 8)
        }
    }
}

enum RankingBoost {
    case exactBaseDomain, exactHotWord, exactURL, baseDomain, chromiumSpecialSearchFunction
    case typeTravelPrefixForLongQuery, autocompleteDefault, customTitlePrefix
    case veryRecentTabOrDocumentBoost, recentlyUseTypeTravel, autocompleteSearchOnly

    var score: Double {
        switch self {
        case .exactBaseDomain, .exactHotWord: 15
        case .autocompleteSearchOnly: 2
        case .exactURL, .baseDomain, .chromiumSpecialSearchFunction, .typeTravelPrefixForLongQuery,
            .autocompleteDefault, .customTitlePrefix, .veryRecentTabOrDocumentBoost, .recentlyUseTypeTravel:
            3
        }
    }

    var weight: Double {
        switch self {
        case .exactBaseDomain, .exactHotWord: 100
        case .exactURL, .baseDomain, .chromiumSpecialSearchFunction, .typeTravelPrefixForLongQuery: 40
        case .autocompleteDefault, .customTitlePrefix, .veryRecentTabOrDocumentBoost, .recentlyUseTypeTravel,
            .autocompleteSearchOnly:
            15
        }
    }
}

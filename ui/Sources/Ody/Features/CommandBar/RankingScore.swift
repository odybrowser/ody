enum RankingScore {
    static func score(_ candidates: inout [RankingCandidate]) {
        guard !candidates.isEmpty else { return }
        let archetypes = normalised(candidates.map(\.archetype))
        var values: [RankingFeature: [Double]] = [:]
        for feature in RankingFeature.allCases {
            let column = normalised(candidates.map { $0.value(feature) })
            values[feature] = feature.weighting.lowerIsBetter ? column.map { -$0 } : column
        }
        for index in candidates.indices {
            var entries: [(score: Double, weight: Double)] = [(archetypes[index], RankingFeature.archetypeWeight)]
            for category in RankingCategory.allCases {
                let members = RankingFeature.allCases.filter { $0.weighting.category == category }
                let total = members.reduce(0) { $0 + $1.weighting.weight }
                let sum = members.reduce(0) { $0 + $1.weighting.weight * values[$1]![index] }
                entries.append((sum / total, category.weight))
            }
            entries += candidates[index].boosts.map { ($0.score, $0.weight) }
            let weight = entries.reduce(0) { $0 + $1.weight }
            candidates[index].score = entries.reduce(0) { $0 + $1.score * $1.weight } / weight
        }
    }

    private static func normalised(_ values: [Double]) -> [Double] {
        let mean = values.reduce(0, +) / Double(values.count)
        let deviation = (values.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / Double(values.count)).squareRoot()
        return values.map { deviation == 0 ? 0 : ($0 - mean) / deviation }
    }
}

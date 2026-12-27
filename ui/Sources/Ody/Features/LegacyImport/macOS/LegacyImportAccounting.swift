import Foundation
import OdyPersistence

enum LegacyImportAccounting {
    static let kinds = [
        "profile", "space", "windowSpace", "favorite", "pinned", "ordinary", "windowTab", "split", "folder",
        "archive", "window", "selection", "session", "undo",
    ]

    static func counts(_ source: LegacySource, planner: LegacyImportPlanner, plan: LegacyImportPlan)
        -> [String: [String: Int]]
    {
        var counts = Dictionary(uniqueKeysWithValues: kinds.map { ($0, ["source": 0]) })
        let state = source.state
        for item in state.tree.items.values {
            switch item.kind {
            case .tab: counts[kind(of: item, in: state), default: [:]]["source", default: 0] += 1
            case .splitView: counts["split"]?["source", default: 0] += 1
            case .folder: counts["folder"]?["source", default: 0] += 1
            case .container: break
            }
        }
        counts["profile"]?["source"] = planner.profiles.count
        counts["space"]?["source"] = state.spaces.count
        counts["windowSpace"]?["source"] = planner.windowSpaces.count
        counts["archive"]?["source"] = state.archive.count
        counts["window"]?["source"] = planner.windows.count
        counts["selection"]?["source"] = planner.windows.count { $0.selectedTabID != nil }
        counts["session"]?["source"] = source.sessions.count
        var primary: Set<[String]> = []
        var copies: Set<[String]> = []
        for mapping in plan.mappings {
            let scoped = ["session", "selection"].contains(mapping.sourceKind)
            let key = [mapping.sourceKind, mapping.source.uuidString, mapping.scope?.uuidString ?? ""]
            if mapping.disposition == "copied" {
                copies.insert(key)
            } else if mapping.scope == nil || scoped, primary.insert(key).inserted {
                counts[mapping.sourceKind, default: [:]][mapping.disposition, default: 0] += 1
            }
        }
        for key in copies { counts[key[0], default: [:]]["copied", default: 0] += 1 }
        for entry in Set(plan.unplaced) { counts[entry.kind, default: [:]]["unplaced", default: 0] += 1 }
        return counts
    }

    static func imbalances(in counts: [String: [String: Int]]) -> [String] {
        counts.keys.sorted().compactMap { kind in
            let entry = counts[kind] ?? [:]
            let accounted = entry.filter { !["source", "copied"].contains($0.key) }.values.reduce(0, +)
            return accounted == entry["source"] ? nil : "\(kind) \(accounted) of \(entry["source"] ?? 0)"
        }
    }

    private static func kind(of item: SidebarItem, in state: SidebarState) -> String {
        var root = item
        var seen: Set<UUID> = []
        while let parent = root.parentID.flatMap({ state.tree[$0] }), seen.insert(parent.id).inserted {
            root = parent
        }
        if state.profiles.contains(where: { $0.favoritesRootID == root.id }) { return "favorite" }
        if state.allSpaces.contains(where: { $0.pinnedRootID == root.id }) { return "pinned" }
        return state.spaces.contains { $0.unpinnedRootID == root.id } ? "ordinary" : "windowTab"
    }
}

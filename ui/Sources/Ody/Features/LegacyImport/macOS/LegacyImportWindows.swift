import Foundation
import OdyApplication
import OdyDomain
import OdyIdentity
import OdyPersistence

extension LegacyImportPlanner {
    func addWindows(to plan: inout LegacyImportPlan) {
        for record in windows.sorted(by: { $0.id.uuidString < $1.id.uuidString }) {
            let kind = record.style.kind
            guard !kind.isPrivate else {
                plan.mappings.append(mapping("window", record.id, to: "none", disposition: "dropped"))
                continue
            }
            let own = state.containers.first { $0.key == record.style.container(of: record.id) }?.value
            let shown = own?.id ?? record.selectedSpaceID
            var window = SavedWindow(
                id: WindowID(record.id), kind: kind, shownSpace: state.space(shown) == nil ? nil : SpaceID(shown))
            if let selected = record.selectedTabID {
                if let choice = selection(selected, in: shown, of: record.id, plan: plan) {
                    window.selection[SpaceID(shown)] = choice
                    plan.mappings.append(
                        LegacyMapping(
                            sourceKind: "selection", source: selected, scope: record.id, targetKind: "content",
                            target: (choice.focus?.rawValue ?? choice.tab.rawValue), profile: nil,
                            disposition: "carried"))
                } else {
                    plan.issues.append(.selectionDropped(window: record.id, tab: selected))
                    plan.mappings.append(
                        LegacyMapping(
                            sourceKind: "selection", source: selected, scope: record.id, targetKind: "none",
                            target: selected, profile: nil, disposition: "dropped"))
                }
            }
            carryState(of: record, into: &window, plan: plan)
            plan.windows.append(window)
            plan.mappings.append(mapping("window", record.id, to: "window", disposition: "retained"))
            if let text = LegacySource.text(record) {
                plan.attributes.append(LegacyAttribute(source: record.id, name: "windowRecord", value: text))
            }
        }
        if let text = sidebarPreferences.flatMap(LegacySource.text) {
            plan.attributes.append(
                LegacyAttribute(source: UUID(uuid: UUID_NULL), name: "sidebarPreferences", value: text))
        }
    }

    private func carryState(of record: LegacyWindowRecord, into window: inout SavedWindow, plan: LegacyImportPlan) {
        let folders = Set(plan.records.flatMap { $0.folders.keys })
        let shared = Set(plan.records.flatMap { $0.spaces.values.filter(\.isShared).map(\.id) })
        window.expandedFolders = Set(record.expandedItems.map(FolderID.init)).intersection(folders)
        window.collapsedPinned = Set(record.collapsedPinnedSpaces.map(SpaceID.init)).intersection(shared)
        var targets: [UUID: [LegacyMapping]] = [:]
        for mapping in plan.mappings where mapping.targetKind == "content" {
            targets[mapping.source, default: []].append(mapping)
        }
        let id = WindowID(record.id)
        for legacy in Set(record.lastActiveDates.keys).union(record.createdDates.keys) {
            let candidates = targets[legacy] ?? []
            let ordered = candidates.filter { $0.scope == record.id } + candidates.filter { $0.scope == nil }
            guard
                let content = ordered.lazy.map({ ContentID($0.target) }).first(where: { content in
                    plan.records.contains { records in
                        records.owner(of: content).flatMap { records.root(of: .tab($0.id)) }
                            .map { $0.window ?? id == id } ?? false
                    }
                })
            else { continue }
            window.recency[content] = SavedWindow.Recency(
                activeAt: record.lastActiveDates[legacy], createdAt: record.createdDates[legacy])
        }
    }

    private func selection(
        _ legacy: UUID, in space: UUID, of window: UUID, plan: LegacyImportPlan
    ) -> SavedWindow.Selected? {
        let candidates = plan.mappings.filter { $0.source == legacy && $0.targetKind == "content" }
        let ordered =
            [window, space].compactMap { scope in candidates.first { $0.scope == scope } }
            + candidates.filter { $0.scope == nil }
        for candidate in ordered {
            let content = ContentID(candidate.target)
            for records in plan.records {
                guard let tab = records.owner(of: content), let root = records.root(of: .tab(tab.id)),
                    root.space == SpaceID(space), root.window ?? WindowID(window) == WindowID(window)
                else { continue }
                return SavedWindow.Selected(tab: tab.id, focus: content)
            }
        }
        return nil
    }

    private func mapping(_ kind: String, _ source: UUID, to target: String, disposition: String) -> LegacyMapping {
        LegacyMapping(
            sourceKind: kind, source: source, targetKind: target, target: source, profile: nil,
            disposition: disposition)
    }
}

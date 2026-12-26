#if DEBUG
    import AppKit
    import OdyApplication

    extension RuntimeReport {
        struct Window: Encodable {
            struct Counts: Encodable {
                let presented: Int
                let pages: Int
                let peeks: Int
                let placeholders: Int
                let browsers: Int
                let dialogs: Int
                let permissionRequests: Int
                let queuedNavigations: Int
            }

            let window: UUID
            let kind: WindowKind?
            let isVisible: Bool
            let canUndo: Bool
            let canRestoreLastClosed: Bool
            let counts: Counts
            let space: UUID?
            let profile: UUID?
            let selected: UUID?
            let presented: [UUID]?
            let pages: [String: UUID]?
            let peeks: [String: UUID]?
            let placeholders: [UUID]?
            let browsers: [UUID]?
            let dialogs: [String: Int]?
            let permissionRequests: [String: Int]?
            let undoName: String?
        }
    }

    extension RuntimeReport.Window {
        @MainActor
        init(_ model: WindowModel, kind: WindowKind?, isPrivate: Bool) {
            let undo = model.window?.undoManager
            let counts = Counts(
                presented: model.presentedTabIDs.count, pages: model.pages.count, peeks: model.peeks.count,
                placeholders: model.placeholders.count, browsers: model.browsers.count,
                dialogs: model.heldDialogCounts.values.reduce(0, +),
                permissionRequests: model.heldPermissionCounts.values.reduce(0, +),
                queuedNavigations: model.features.navigation.waiting.count)
            guard !isPrivate else {
                self.init(
                    window: model.id, kind: kind, isVisible: model.window?.isVisible ?? false,
                    canUndo: undo?.canUndo ?? false, canRestoreLastClosed: model.canRestoreLastClosed, counts: counts,
                    space: nil, profile: nil, selected: nil, presented: nil, pages: nil, peeks: nil,
                    placeholders: nil, browsers: nil, dialogs: nil, permissionRequests: nil, undoName: nil)
                return
            }
            self.init(
                window: model.id, kind: kind, isVisible: model.window?.isVisible ?? false,
                canUndo: undo?.canUndo ?? false, canRestoreLastClosed: model.canRestoreLastClosed, counts: counts,
                space: model.selectedSpaceID, profile: model.shownProfileID, selected: model.selectedTabID,
                presented: model.presentedTabIDs,
                pages: Dictionary(uniqueKeysWithValues: model.pages.map { ($0.key.uuidString, $0.value.id) }),
                peeks: Dictionary(uniqueKeysWithValues: model.peeks.map { ($0.key.uuidString, $0.value.id) }),
                placeholders: model.placeholders.keys.sorted { $0.uuidString < $1.uuidString },
                browsers: model.browsers.keys.sorted { $0.uuidString < $1.uuidString },
                dialogs: Dictionary(
                    uniqueKeysWithValues: model.heldDialogCounts.map { ($0.key.uuidString, $0.value) }),
                permissionRequests: Dictionary(
                    uniqueKeysWithValues: model.heldPermissionCounts.map { ($0.key.uuidString, $0.value) }),
                undoName: undo?.undoActionName ?? "")
        }
    }
#endif

import Foundation
import Observation
import OdyDomain
import OdyIdentity

@MainActor
@Observable
package final class SpaceEditorController {
    package static let themeUndoName = "Update Theme"

    package private(set) var creation: SpaceCreation? {
        didSet { if (creation == nil) != (oldValue == nil) { host?.spaceCreationChanged() } }
    }
    package private(set) var styling: SpaceStyling?
    package var presetPage = 0
    @ObservationIgnored package weak var host: (any SpaceEditorHost)?
    @ObservationIgnored private let records: any SpaceRecords
    @ObservationIgnored private let conversion: any ThemeColorConversion
    @ObservationIgnored private let undo: any UndoRegistering

    package init(records: any SpaceRecords, conversion: any ThemeColorConversion, undo: any UndoRegistering) {
        self.records = records
        self.conversion = conversion
        self.undo = undo
    }

    package var spaces: [SpaceEntry] { records.spaces }

    package func space(_ id: SpaceID) -> SpaceEntry? { records.space(id) }

    package func customTheme(of space: SpaceID) -> WindowTheme? {
        if let styling, styling.space == space { return styling.editor.theme(using: conversion) }
        return records.space(space)?.theme
    }

    package var creationTheme: WindowTheme? { creation?.styleEditor.theme(using: conversion) }

    package var creationIndex: Int? {
        guard let creation else { return nil }
        let spaces = records.spaces
        return creation.insertAfter.flatMap { id in spaces.firstIndex { $0.id == id } }.map { $0 + 1 } ?? spaces.count
    }

    package func beginCreation(after space: SpaceID? = nil, moving items: [ItemID] = []) {
        guard creation == nil, let host, host.editsSpaces,
            let profile = host.shownSpace.flatMap(records.space)?.profile
        else { return }
        host.leaveForSpaceCreation()
        creation = SpaceCreation(
            insertAfter: space, profile: profile, styleEditor: SpaceStyleEditor(using: conversion), moving: items)
    }

    package func updateCreation(_ change: (inout SpaceCreation) -> Void) {
        guard var edited = creation else { return }
        change(&edited)
        creation = edited
    }

    package func updateCreationStyle(_ change: (inout SpaceStyleEditor) -> SpaceStyleEditor.State?) {
        updateCreation { _ = change(&$0.styleEditor) }
    }

    package func cancelCreation() {
        guard let creation else { return }
        if creation.phase == .animating { return completeCreation(selecting: false) }
        self.creation = nil
    }

    package func triggerCreation(reducingMotion: Bool) {
        guard let creation, creation.canCreate, creation.phase == .editing else { return }
        if reducingMotion { return completeCreation() }
        updateCreation { $0.phase = .animating }
    }

    package func completeCreation(selecting: Bool = true) {
        guard let creation, creation.canCreate else { return }
        self.creation = nil
        let shown = host?.shownSpace.flatMap(records.space)?.profile
        guard let profile = records.holds(creation.profile) ? creation.profile : shown,
            let created = records.add(
                name: creation.name, profile: profile, icon: creation.icon,
                theme: creation.styleEditor.theme(using: conversion), after: creation.insertAfter)
        else { return }
        host?.created(movingItems: !creation.moving.isEmpty)
        if !creation.moving.isEmpty { host?.move(creation.moving, to: created) }
        if selecting { host?.show(created) }
    }

    package func presentStyleEditor(for space: SpaceID, from origin: SpaceStyling.Origin) {
        guard let entry = records.space(space) else { return }
        dismissStyleEditor()
        if origin == .sidebar { host?.show(space) }
        styling = SpaceStyling(
            space: space, origin: origin, editor: SpaceStyleEditor(theme: entry.theme, using: conversion))
    }

    package func updateStyleEditor(_ change: (inout SpaceStyleEditor) -> SpaceStyleEditor.State?) {
        guard var edited = styling else { return }
        let old = change(&edited.editor)
        styling = edited
        if let old { fileUndo(restoring: edited.editor.theme(for: old, using: conversion), for: edited.space) }
    }

    package func dismissStyleEditor() {
        guard let ended = styling else { return }
        styling = nil
        let theme = ended.editor.theme(using: conversion)
        if theme != ended.editor.originalTheme { setTheme(theme, for: ended.space) }
    }

    package func rename(_ space: SpaceID, to name: String) { records.rename(space, to: name) }

    package func setIcon(_ icon: String?, for space: SpaceID) {
        guard let entry = records.space(space), entry.icon != icon else { return }
        records.setIcon(icon, for: space)
    }

    package func move(_ space: SpaceID, to index: Int) {
        guard let current = records.spaces.firstIndex(where: { $0.id == space }), current != index else { return }
        records.move(space, to: index)
    }

    private func setTheme(_ theme: WindowTheme?, for space: SpaceID) {
        if records.space(space) != nil { records.setTheme(theme, for: space) }
    }

    private func fileUndo(restoring theme: WindowTheme?, for space: SpaceID) {
        undo.register(Self.themeUndoName, id: UUID()) { [weak self] in self?.restore(theme, for: space) }
    }

    private func restore(_ theme: WindowTheme?, for space: SpaceID) {
        guard let entry = records.space(space) else { return }
        let editing = styling?.space == space
        fileUndo(restoring: editing ? styling?.editor.theme(using: conversion) : entry.theme, for: space)
        setTheme(theme, for: space)
        if editing { styling?.editor = SpaceStyleEditor(theme: theme, using: conversion) }
    }
}

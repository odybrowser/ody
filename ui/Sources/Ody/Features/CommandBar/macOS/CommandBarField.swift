import AppKit
import ODK
import OdyApplication
import OdyDomain
import SwiftUI

private final class CommandBarTextField: NSTextField {
    private let commandBarUndoManager = UndoManager()
    var joinedWindow: () -> Void = {}

    override var undoManager: UndoManager? { commandBarUndoManager }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil { joinedWindow() }
    }
}

struct CommandBarField: NSViewRepresentable {
    let bar: CommandBar
    let controller: CommandBarController
    let isUnderDialog: Bool
    let isDark: Bool
    let font: NSFont

    func makeCoordinator() -> Coordinator { Coordinator(bar: bar, controller: controller) }

    static let font = NSFont.systemFont(ofSize: 18, weight: .medium)

    private var placeholder: String { bar.scope == nil ? "Search or Enter URL…" : "Search…" }

    private func style(_ field: NSTextField) {
        field.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
        field.placeholderAttributedString = NSAttributedString(
            string: placeholder,
            attributes: [
                .font: font,
                .foregroundColor: isDark ? NSColor.white.withAlphaComponent(0.55) : .black.withAlphaComponent(0.5),
            ])
    }

    func makeNSView(context: Context) -> NSTextField {
        let field = CommandBarTextField()
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = font
        style(field)
        field.cell?.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.delegate = context.coordinator
        let coordinator = context.coordinator
        coordinator.field = field
        coordinator.isUnderDialog = isUnderDialog
        coordinator.show(bar.field, in: field)
        NotificationCenter.default.addObserver(
            coordinator, selector: #selector(Coordinator.selectionChanged(_:)),
            name: NSTextView.didChangeSelectionNotification, object: nil)
        field.joinedWindow = { [weak coordinator] in coordinator?.joinedWindow() }
        if !isUnderDialog { DispatchQueue.main.async { coordinator.focus() } }
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        let coordinator = context.coordinator
        coordinator.bar = bar
        style(field)
        if isUnderDialog != coordinator.isUnderDialog {
            coordinator.isUnderDialog = isUnderDialog
            if !isUnderDialog { coordinator.focus() }
        }
        let editor = field.currentEditor() as? NSTextView
        guard editor?.hasMarkedText() != true else { return }
        let shown = bar.field
        guard shown != coordinator.shown else { return }
        coordinator.show(shown, in: field)
    }

    static func dismantleNSView(_ field: NSTextField, coordinator: Coordinator) {
        NotificationCenter.default.removeObserver(coordinator)
    }

    @MainActor
    final class Coordinator: NSObject, NSTextFieldDelegate {
        var bar: CommandBar
        let controller: CommandBarController
        weak var field: NSTextField?
        private(set) var shown = CommandBar.FieldText(string: "", selection: NSRange())
        var isUnderDialog = false
        private var isShowing = false
        private var awaitsWindow = false

        init(bar: CommandBar, controller: CommandBarController) {
            self.bar = bar
            self.controller = controller
        }

        func show(_ text: CommandBar.FieldText, in field: NSTextField) {
            isShowing = true
            defer { isShowing = false }
            shown = text
            if field.stringValue != text.string { field.stringValue = text.string }
            (field.currentEditor() as? NSTextView)?.setSelectedRange(text.selection)
        }

        func focus() {
            guard let field else { return }
            awaitsWindow = field.window == nil
            guard !awaitsWindow else { return }
            isShowing = true
            defer { isShowing = false }
            field.window?.makeFirstResponder(field)
            (field.currentEditor() as? NSTextView)?.setSelectedRange(shown.selection)
        }

        func joinedWindow() {
            guard awaitsWindow else { return }
            DispatchQueue.main.async { [weak self] in
                guard let self, awaitsWindow else { return }
                awaitsWindow = false
                if !isUnderDialog { focus() }
            }
        }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            let editor = field.currentEditor() as? NSTextView
            let string = field.stringValue
            let length = (string as NSString).length
            let selection = editor?.selectedRange() ?? NSRange(location: length, length: 0)
            let deleting =
                length < (shown.string as NSString).length && selection.location <= shown.selection.location
            shown = CommandBar.FieldText(string: string, selection: selection)
            bar.edit(string, selection: selection, deleting: deleting, composing: editor?.hasMarkedText() == true)
        }

        @objc func selectionChanged(_ notification: Notification) {
            guard !isShowing, let field, let editor = notification.object as? NSTextView,
                editor === field.currentEditor(), !editor.hasMarkedText(), field.stringValue == shown.string
            else { return }
            let selection = editor.selectedRange()
            guard selection != shown.selection else { return }
            shown.selection = selection
            bar.selectText(selection, in: shown.string)
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            switch selector {
            case #selector(NSResponder.moveUp(_:)): bar.moveSelection(-1)
            case #selector(NSResponder.moveDown(_:)): bar.moveSelection(1)
            case #selector(NSResponder.insertNewline(_:)), #selector(NSResponder.insertNewlineIgnoringFieldEditor(_:)):
                bar.submit(NSApp.currentEvent?.modifierFlags ?? [])
            case Selector(("noop:")) where [36, 76].contains(NSApp.currentEvent?.keyCode):
                bar.submit(NSApp.currentEvent?.modifierFlags ?? [])
            case #selector(NSResponder.cancelOperation(_:)): if !bar.cancelScope() { controller.close() }
            case #selector(NSResponder.insertTab(_:)): bar.pressTab()
            case #selector(NSResponder.deleteBackward(_:))
            where bar.scope != nil && textView.selectedRange() == NSRange(location: 0, length: 0):
                bar.leaveScopeBackward()
            case #selector(NSResponder.deleteForward(_:))
            where NSApp.currentEvent?.modifierFlags.contains(.shift) == true:
                bar.deleteSelectedRow()
            default: return false
            }
            return true
        }
    }
}

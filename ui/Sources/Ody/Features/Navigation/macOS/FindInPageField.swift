import AppKit
import SwiftUI

struct FindInPageField: NSViewRepresentable {
    let text: String
    let focuses: Bool
    let textColor: NSColor
    let onChange: (String) -> Void
    let onNext: (_ forward: Bool) -> Void
    let onDismiss: () -> Void
    let onFocus: () -> Void

    func makeNSView(context: Context) -> FindInPageTextField {
        let field = FindInPageTextField()
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.cell?.wraps = false
        field.font = .systemFont(ofSize: 13)
        field.placeholderString = "Find in page..."
        field.delegate = context.coordinator
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    func updateNSView(_ field: FindInPageTextField, context: Context) {
        context.coordinator.field = self
        field.textColor = textColor
        if field.stringValue != text { field.stringValue = text }
        guard focuses else { return }
        DispatchQueue.main.async {
            guard let window = field.window else { return }
            window.makeFirstResponder(field)
            onFocus()
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(field: self) }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var field: FindInPageField

        init(field: FindInPageField) { self.field = field }

        func controlTextDidChange(_ notification: Notification) {
            guard let control = notification.object as? NSTextField else { return }
            field.onChange(control.stringValue)
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            switch selector {
            case #selector(NSResponder.cancelOperation(_:)): field.onDismiss()
            case #selector(NSResponder.insertNewline(_:)):
                field.onNext(NSApp.currentEvent?.modifierFlags.contains(.shift) != true)
            case #selector(NSResponder.moveUp(_:)): field.onNext(false)
            case #selector(NSResponder.moveDown(_:)): field.onNext(true)
            default: return false
            }
            return true
        }
    }
}

final class FindInPageTextField: NSTextField {
    @objc(arc_performFindPanelAction:) func arcPerformFindPanelAction(_ sender: Any?) {
        if (sender as? NSMenuItem)?.tag == NSTextFinder.Action.showFindInterface.rawValue {
            currentEditor()?.selectAll(nil)
        } else {
            nextResponder?.tryToPerform(#selector(arcPerformFindPanelAction(_:)), with: sender)
        }
    }
}

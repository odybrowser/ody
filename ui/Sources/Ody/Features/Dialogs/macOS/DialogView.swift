import ODK
import OdyDialogs
import SwiftUI

struct DialogView: View {
    let requests: PageRequestCenter
    let dialog: PageDialog
    @State private var text = ""
    @State private var suppress = false
    @FocusState private var fieldFocused: Bool
    @Environment(\.colorScheme) private var colorScheme

    static func scrim(dark: Bool) -> NSColor {
        dark ? NSColor(white: 0.094, alpha: 0.61) : NSColor(white: 0.667, alpha: 0.6)
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
        ZStack {
            Backdrop(onClick: {}, color: Self.scrim(dark: colorScheme == .dark))
            KeyTrap(onReturn: accept, onEscape: cancellable ? cancel : {})
            if #available(macOS 26, *) {
                panel.frame(width: wide ? 448 : 260).glassEffect(.regular, in: shape)
            } else {
                panel.frame(width: wide ? 448 : 260).background(.regularMaterial, in: shape)
            }
        }
        .onAppear {
            guard case .prompt(let defaultText) = dialog.kind else { return }
            text = defaultText
            DispatchQueue.main.async {
                fieldFocused = true
                DispatchQueue.main.async { (NSApp.keyWindow?.firstResponder as? NSTextView)?.selectAll(nil) }
            }
        }
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !title.isEmpty {
                Text(title).font(.system(size: 13, weight: .semibold))
            }
            if !message.isEmpty {
                Text(message)
                    .font(.system(size: 13))
                    .lineLimit(12)
                    .truncationMode(.tail)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if case .prompt = dialog.kind {
                TextField("", text: $text)
                    .textFieldStyle(.roundedBorder)
                    .focused($fieldFocused)
                    .onSubmit(accept)
            }
            if dialog.offersSuppression {
                Toggle("Don't show this again", isOn: $suppress)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 12))
            }
            HStack(spacing: 8) {
                if cancellable {
                    Button(action: cancel) { Text("Cancel").frame(maxWidth: .infinity) }
                        .keyboardShortcut(.cancelAction)
                }
                Button(action: accept) { Text(reload?.accept ?? "OK").frame(maxWidth: .infinity) }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
            }
            .controlSize(.large)
            .padding(.top, 4)
        }
        .padding(20)
    }

    private var cancellable: Bool { dialog.kind != .alert }

    private var reload: ReloadPrompt? { requests.reloadPrompt(of: dialog) }
    private var title: String { reload?.title ?? dialog.title }
    private var message: String { reload?.message ?? dialog.message }

    private var wide: Bool { message.count > 90 || message.contains("\n") }

    private func accept() {
        requests.answer(dialog, accepting: true, text: text, suppress: suppress)
    }

    private func cancel() {
        requests.answer(dialog, accepting: false, suppress: suppress)
    }
}

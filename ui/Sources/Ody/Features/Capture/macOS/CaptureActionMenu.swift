import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct CaptureActionMenu: View {
    let result: CapturedRegion
    let capture: CaptureController
    let source: URL?
    let pageID: UUID
    let retake: () -> Void
    let edit: () -> Void

    private enum Action: String, CaseIterable {
        case library = "Save to Library", copy = "Copy", save = "Save…", message = "Send via iMessage…"
        case edit = "Edit", retake = "Retake", easel = "New Easel"

        var symbol: String {
            switch self {
            case .library: "circle"
            case .copy: "doc.on.doc"
            case .save: "square.and.arrow.down.fill"
            case .message: "message.fill"
            case .edit: "pencil.and.outline"
            case .retake: "arrow.counterclockwise"
            case .easel: "plus"
            }
        }
    }

    @State private var query = ""
    @State private var hovered: Action?
    @FocusState private var searching: Bool

    private var isSaved: Bool { result.isSaved(in: capture.library) }

    private func title(_ action: Action) -> String {
        action == .library && isSaved ? "Saved to Library" : action.rawValue
    }

    private var matches: [Action] {
        Action.allCases.filter { action in
            query.isEmpty || title(action).localizedCaseInsensitiveContains(query)
                || (action == .library && isSaved && "Remove from Library".localizedCaseInsensitiveContains(query))
        }
    }

    var body: some View {
        VStack(spacing: 4) {
            TextField("Send To…", text: $query)
                .textFieldStyle(.plain)
                .focused($searching)
                .onSubmit {
                    guard let action = matches.first else { return }
                    if action == .library && isSaved && query.isEmpty {
                        capture.host?.show(.savedToLibrary, on: pageID)
                    } else {
                        perform(action)
                    }
                }
                .padding(.horizontal, 9).frame(height: 30)
                .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 6))
                .padding(.bottom, 5)
            ForEach(matches, id: \.self) { action in
                if query.isEmpty && (action == .edit || action == .easel) {
                    Divider().overlay(.white.opacity(0.09))
                }
                Button {
                    perform(action)
                } label: {
                    HStack(spacing: 8) {
                        Image(
                            systemName: action == .library && isSaved ? "checkmark.circle.fill" : action.symbol
                        )
                        .foregroundStyle(.white.opacity(0.45)).frame(width: 18)
                        Text(title(action))
                        Spacer(minLength: 0)
                        if action == .library && isSaved {
                            Text("Remove").font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.white.opacity(0.45))
                        }
                    }
                    .padding(.horizontal, 8).frame(height: 33)
                    .background(
                        hovered == action ? Color(red: 0.25, green: 0.24, blue: 0.39) : .clear,
                        in: RoundedRectangle(cornerRadius: 6)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(action == .library && isSaved ? "Remove from Library" : action.rawValue)
                .accessibilityValue(action == .library && isSaved ? "Saved to Library" : "")
                .disabled(action == .easel)
                .onHover { inside in
                    if inside { hovered = action } else if hovered == action { hovered = nil }
                }
            }
        }
        .font(.system(size: 14, weight: .medium))
        .padding(10)
        .frame(idealWidth: 270, maxWidth: .infinity, alignment: .leading)
        .background(Color(red: 0.125, green: 0.109, blue: 0.21), in: RoundedRectangle(cornerRadius: 8))
        .environment(\.colorScheme, .dark)
        .onAppear { searching = true }
    }

    private func perform(_ action: Action) {
        do {
            switch action {
            case .library:
                if isSaved {
                    try result.remove(from: capture.library)
                    capture.host?.show(.removedFromLibrary, on: pageID)
                } else {
                    try result.store(result.image, in: capture.library, from: source)
                    capture.host?.show(.savedToLibrary, on: pageID)
                }
            case .copy: capture.copy(try result.png(), for: pageID)
            case .save:
                guard let window = capture.host?.window else { return }
                let data = try result.png()
                let panel = NSSavePanel()
                panel.allowedContentTypes = [.png]
                panel.nameFieldStringValue = "Capture.png"
                panel.beginSheetModal(for: window) { response in
                    guard response == .OK, let file = panel.url else { return }
                    do { try data.write(to: file, options: .atomic) } catch { window.presentError(error) }
                }
            case .message:
                let items = [NSImage(cgImage: result.image, size: .zero)]
                guard let service = NSSharingService(named: .composeMessage), service.canPerform(withItems: items)
                else {
                    capture.host?.show(.messagesUnavailable, on: pageID)
                    return
                }
                service.perform(withItems: items)
            case .edit: edit()
            case .retake: retake()
            case .easel: break
            }
        } catch { capture.host?.window?.presentError(error) }
    }
}

package enum CaptureProjectPrompt: CaseIterable, Sendable {
    case remove, missing, unreadable

    package static let removeTitle = "Remove Editable Copy"
    package static let editTitle = "Edit Original"

    package var title: String {
        switch self {
        case .remove: "Remove the editable copy?"
        case .missing: "This capture’s editable copy is missing."
        case .unreadable: "This capture’s editable copy can’t be opened."
        }
    }

    package var text: String {
        switch self {
        case .remove:
            "The image in your Library stays as it is. Its marks, redactions included, can no longer be changed "
                + "or taken off, and the original is deleted from Ody."
        case .missing, .unreadable: "The flattened image is still here; its marks can’t be edited."
        }
    }

    package var action: String? { self == .remove ? "Remove" : nil }
}

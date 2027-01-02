package enum CaptureProjectPrompt: CaseIterable, Sendable {
    case keep, remove, missing, unreadable

    package static let keepTitle = "Keep Editable Copy"
    package static let removeTitle = "Remove Editable Copy"
    package static let editTitle = "Edit Original"

    package var title: String {
        switch self {
        case .keep: "Keep an editable copy of this capture?"
        case .remove: "Remove the editable copy?"
        case .missing: "This capture’s editable copy is missing."
        case .unreadable: "This capture’s editable copy can’t be opened."
        }
    }

    package var text: String {
        switch self {
        case .keep:
            "Ody will store the original screenshot, every mark and any placed images with this capture in your "
                + "Library on this Mac. Anyone who can open that copy can remove redactions and see what they "
                + "cover. Copy, Save…, sharing and the image in Media stay flattened and never include it."
        case .remove:
            "The image in your Library stays as it is. Its marks can no longer be edited, and the original is "
                + "deleted from Ody."
        case .missing, .unreadable: "The flattened image is still here; its marks can’t be edited."
        }
    }

    package var action: String? {
        switch self {
        case .keep: Self.keepTitle
        case .remove: "Remove"
        case .missing, .unreadable: nil
        }
    }
}

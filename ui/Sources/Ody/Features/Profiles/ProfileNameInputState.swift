import Foundation

package enum ProfileName {
    package static let reserved = ProfileNames.reserved
}

package struct ProfileNameInputState {
    package var limit = 500
    package let existingProfileNames: Set<String>
    package var profileNameRawValue = "" {
        didSet {
            let line = profileNameRawValue.components(separatedBy: .newlines).joined(separator: " ")
            let cut = String(line.prefix(limit))
            if cut != profileNameRawValue { profileNameRawValue = cut }
        }
    }

    package init(existingProfileNames: Set<String>) {
        self.existingProfileNames = existingProfileNames
    }

    package var trimmed: String { profileNameRawValue.trimmingCharacters(in: .whitespaces) }

    package var isValid: Bool { !trimmed.isEmpty && error == nil }

    package var error: String? {
        if existingProfileNames.contains(trimmed) { return "A Profile with that name already exists." }
        return ProfileName.reserved.contains(trimmed) ? "Invalid Profile name." : nil
    }
}

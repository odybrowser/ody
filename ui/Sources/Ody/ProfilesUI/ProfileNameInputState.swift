import Foundation
import OdyApplication

enum ProfileName {
    static let reserved = ProfileNames.reserved
}

struct ProfileNameInputState {
    var limit = 500
    let existingProfileNames: Set<String>
    var profileNameRawValue = "" {
        didSet {
            let line = profileNameRawValue.components(separatedBy: .newlines).joined(separator: " ")
            let cut = String(line.prefix(limit))
            if cut != profileNameRawValue { profileNameRawValue = cut }
        }
    }

    var trimmed: String { profileNameRawValue.trimmingCharacters(in: .whitespaces) }

    var isValid: Bool { !trimmed.isEmpty && error == nil }

    var error: String? {
        if existingProfileNames.contains(trimmed) { return "A Profile with that name already exists." }
        return ProfileName.reserved.contains(trimmed) ? "Invalid Profile name." : nil
    }
}

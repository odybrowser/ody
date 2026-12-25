import OdyDomain

package struct DirectoryViolation: Error, Hashable, Sendable, Codable {
    package enum Rule: String, Hashable, Sendable, Codable {
        case duplicateReference
        case privateContext
        case unknownSpace
        case unlistedSpace
    }

    package let rule: Rule
    package let subject: String
}

extension ContextStores {
    package func directoryViolations() -> [DirectoryViolation] {
        var violations: [DirectoryViolation] = []
        var listed: Set<SpaceID> = []
        for reference in directory.references {
            let subject = "\(reference.space)"
            if !listed.insert(reference.space).inserted {
                violations.append(DirectoryViolation(rule: .duplicateReference, subject: subject))
            }
            if reference.context.isPrivate {
                violations.append(DirectoryViolation(rule: .privateContext, subject: subject))
            }
            if stores[reference.context]?.records.spaces[reference.space]?.isShared != true {
                violations.append(DirectoryViolation(rule: .unknownSpace, subject: subject))
            }
        }
        for store in regularStores {
            for space in store.records.spaces.values where space.isShared && !listed.contains(space.id) {
                violations.append(DirectoryViolation(rule: .unlistedSpace, subject: "\(space.id)"))
            }
        }
        return violations
    }
}

import OdyDomain

package struct DirectoryViolation: Error, Hashable, Sendable, Codable {
    package enum Rule: String, Hashable, Sendable, Codable {
        case duplicateContext
        case duplicateReference
        case privateContext
        case unknownSpace
        case unlistedSpace
        case ambiguousOwner
        case ambiguousWindow
    }

    package let rule: Rule
    package let subject: String
}

extension ContextStores: RecordAdmission {
    package func directoryViolations() -> [DirectoryViolation] {
        Self.violations(in: stores.values.map(\.records), directory: directory)
    }

    package func rejection(of records: ContextRecords) -> EditRejection? {
        var all = stores.mapValues(\.records)
        all[records.context] = records
        return Self.violations(in: Array(all.values), directory: directory).first.map {
            EditRejection(.directory, "\($0.rule.rawValue) \($0.subject)")
        }
    }

    static func violations(in records: [ContextRecords], directory: SpaceDirectory) -> [DirectoryViolation] {
        var violations: [DirectoryViolation] = []
        var contexts: Set<ContextID> = []
        var owners: [SpaceID: ContextID] = [:]
        var windows: Set<WindowID> = []
        for record in records.sorted(by: { "\($0.context)" < "\($1.context)" }) {
            if !contexts.insert(record.context).inserted {
                violations.append(DirectoryViolation(rule: .duplicateContext, subject: "\(record.context)"))
            }
            for space in record.spaces.values.sorted(by: { "\($0.id)" < "\($1.id)" }) {
                if let other = owners.updateValue(record.context, forKey: space.id), other != record.context {
                    violations.append(DirectoryViolation(rule: .ambiguousOwner, subject: "\(space.id)"))
                }
                if let window = space.owningWindow, !windows.insert(window).inserted {
                    violations.append(DirectoryViolation(rule: .ambiguousWindow, subject: "\(window)"))
                }
                let isListed = space.isShared && !record.context.isPrivate
                if isListed, directory.context(of: space.id) != record.context {
                    violations.append(DirectoryViolation(rule: .unlistedSpace, subject: "\(space.id)"))
                }
            }
        }
        var listed: Set<SpaceID> = []
        for reference in directory.references {
            let subject = "\(reference.space)"
            if !listed.insert(reference.space).inserted {
                violations.append(DirectoryViolation(rule: .duplicateReference, subject: subject))
            }
            if reference.context.isPrivate {
                violations.append(DirectoryViolation(rule: .privateContext, subject: subject))
            }
            let owner = records.first { $0.context == reference.context }
            if owner?.spaces[reference.space]?.isShared != true {
                violations.append(DirectoryViolation(rule: .unknownSpace, subject: subject))
            }
        }
        return violations
    }
}

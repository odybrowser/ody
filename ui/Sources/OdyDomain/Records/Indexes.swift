import OdyIdentity

extension ContextRecords {
    func derivedParents() throws(InvariantViolation) -> [ItemID: ParentID] {
        var parents: [ItemID: ParentID] = [:]
        for (parent, items) in membership {
            for item in items where parents.updateValue(parent, forKey: item) != nil {
                throw InvariantViolation(.oneParent, "\(item)")
            }
        }
        return parents
    }

    func derivedOwners() throws(InvariantViolation) -> [ContentID: TabID] {
        var owners: [ContentID: TabID] = [:]
        for tab in tabs.values {
            for content in tab.contents where owners.updateValue(tab.id, forKey: content.id) != nil {
                throw InvariantViolation(.oneOwner, "\(content.id)")
            }
        }
        return owners
    }
}

#if DEBUG
    import Foundation

    @MainActor
    struct RehearsalBindings {
        private var values: [String: String] = [:]

        mutating func record(_ opened: WindowModel) -> [String: String] {
            let number = values.keys.count { $0.hasPrefix("$window") }
            let added = [
                "$window\(number)": opened.id.uuidString, "$space\(number)": opened.selectedSpaceID.uuidString,
                "$profile\(number)": (opened.space?.profileID ?? SidebarProfile.defaultID).uuidString,
            ]
            values.merge(added) { _, new in new }
            return added
        }

        mutating func set(_ added: [String: String]) {
            values.merge(added) { _, new in new }
        }

        func bind(_ value: Any) -> Any {
            switch value {
            case let text as String: values[text] ?? text
            case let list as [Any]: list.map(bind)
            case let object as [String: Any]: object.mapValues(bind)
            default: value
            }
        }
    }
#endif

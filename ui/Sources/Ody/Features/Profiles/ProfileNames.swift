package enum ProfileNames {
    package static let reserved: Set<String> = ["System Profile", "Guest Profile", "__ARC_SYSTEM_PROFILE"]

    package static func isValid(_ name: String) -> Bool {
        !name.isEmpty && name.count <= 500 && !name.contains(where: \.isNewline) && !reserved.contains(name)
    }
}

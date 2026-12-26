package enum LittleRestoring {
    package static func restores(isLittle: Bool, afterAutomaticUpdate: Bool) -> Bool {
        !isLittle || afterAutomaticUpdate
    }
}

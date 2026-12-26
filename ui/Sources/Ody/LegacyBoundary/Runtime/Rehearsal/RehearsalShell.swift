#if DEBUG
    import Foundation
    import OdyApplication

    @MainActor
    struct RehearsalShell {
        var open: (WindowStyle) -> WindowModel?
        var reopen: (WindowRecord) -> WindowModel?
        var openLittle: (URL?) -> WindowModel?
        var close: (UUID) -> Void
        var requestClose: (UUID) -> Void
        var quit: () -> Void
        var scriptQuit:
            (_ downloads: [Bool], _ failures: [QuitRecovery], _ delay: Duration, _ before: @escaping () -> Void) -> Void
        var quitCoordinator: () -> QuitCoordinator
    }
#endif

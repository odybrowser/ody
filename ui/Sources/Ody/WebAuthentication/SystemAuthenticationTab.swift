import Foundation

/// Dia's `systemAuthenticationHandlers`, with the tab to show again once the sign-in's tab has gone.
struct SystemAuthenticationTab {
    /// True for the address the sign-in ends on, which the page then never loads.
    let handleCallback: @MainActor (URL) -> Bool
    /// The tab went before the sign-in ended.
    let onClose: @MainActor () -> Void
    let previous: UUID?
}

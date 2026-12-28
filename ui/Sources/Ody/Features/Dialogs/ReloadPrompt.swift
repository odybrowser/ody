package struct ReloadPrompt {
    package let title: String
    package let message: String
    package let accept: String
    package let cancelled: @MainActor () -> Void

    package init(title: String, message: String, accept: String, cancelled: @escaping @MainActor () -> Void) {
        self.title = title
        self.message = message
        self.accept = accept
        self.cancelled = cancelled
    }
}

package struct WindowSituation: Equatable, Sendable {
    package enum Surface: Sendable { case regular, standalone, little, incognito }

    package var surface: Surface
    package var isAnswering: Bool
    package var isCreatingSpace: Bool

    package init(surface: Surface, isAnswering: Bool, isCreatingSpace: Bool) {
        self.surface = surface
        self.isAnswering = isAnswering
        self.isCreatingSpace = isCreatingSpace
    }
}

package struct TopBarColorSample: Equatable, Sendable {
    package static let convergenceDistance = 0.015

    package var red: Double
    package var green: Double
    package var blue: Double

    package init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    package func distance(to other: TopBarColorSample) -> Double {
        let (red, green, blue) = (red - other.red, green - other.green, blue - other.blue)
        return (red * red + green * green + blue * blue).squareRoot()
    }
}

import AppKit
import OdyApplication

@MainActor
protocol WindowCommandResponder: NSWindowController {
    var features: WindowFeatures { get }
}

enum WindowRestorationKeys {
    static let isLittle = "isLittleArc"
    static let isMiniaturized = "isMiniaturized"
    static let isFullscreen = "isFullscreen"
}

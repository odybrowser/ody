import OdyDomain
import SwiftUI

struct OdyToolTipConfiguration: Equatable {
    static let rowDelay: TimeInterval = 0.6
    static let controlDelay: TimeInterval = 0.45

    var title: String
    var subtitle: String?
    var shortcut: ARCKeyboardShortcut?
    var delay: TimeInterval = controlDelay
    var priority: Int = 0
}

@MainActor
protocol ToolTipOwner {
    var toolTipController: OdyToolTipController { get }
    var toolTipTheme: WindowTheme { get }
}

enum OdyToolTipCorner: Equatable {
    case topLeading
    case topTrailing
    case bottomLeading
    case bottomTrailing
}

struct OdyToolTipPalette: Equatable {
    let background: Color
    let title: Color
    let subtitle: Color
    let keyBackground: Color
    let keyBorder: Color
    let keyForeground: Color
    var border = Color.clear

    @MainActor
    static func forWindow(_ window: NSWindow) -> Self {
        var owner: NSWindow? = window
        var theme = WindowTheme.default
        var appearance = window.effectiveAppearance
        while let current = owner {
            if let owner = current.contentViewController as? any ToolTipOwner {
                theme = owner.toolTipTheme
                appearance = current.effectiveAppearance
                break
            }
            owner = current.parent ?? current.sheetParent
        }
        let scheme: ColorScheme = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? .dark : .light
        return .space(theme.semanticColorPalette[scheme])
    }

    static func pictureInPicture(_ appearance: NSAppearance) -> Self {
        let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        let background = isDark ? Color(white: 0.169) : .white
        let ink: Color = isDark ? .white : .black
        return Self(
            background: background, title: ink, subtitle: ink.opacity(0.7), keyBackground: ink.opacity(0.2),
            keyBorder: ink.opacity(0.65), keyForeground: ink, border: .white.opacity(isDark ? 0.1 : 0))
    }

    static func developerToolbar(_ palette: WindowTheme.SemanticColorPalette) -> Self {
        Self(
            background: palette.backgroundExtra.color, title: palette.maxContrastColor.color,
            subtitle: palette.foregroundPrimary.color, keyBackground: palette.maxContrastColor.color,
            keyBorder: palette.foregroundSecondary.color, keyForeground: palette.backgroundExtra.color)
    }

    static func space(_ palette: WindowTheme.SemanticColorPalette) -> Self {
        let background = palette.minContrastColor
        let ink = palette.maxContrastColor
        return Self(
            background: background.color, title: ink.color, subtitle: ink.opacity(0.7).over(background).color,
            keyBackground: palette.foregroundSecondary.opacity(0.2).over(background).color,
            keyBorder: palette.foregroundSecondary.opacity(0.65).over(background).color,
            keyForeground: ink.color)
    }
}

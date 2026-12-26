import AppKit
import ODK
import OdyApplication
import SwiftUI

enum ImportColor {
    static let sheet = dynamic(0xFBFCFF, 0x151D30)
    static let accent = dynamic(0x4357F4, 0x3239FB)
    static let body = dynamic(0x565C72, 0x8A8E98)
    static let note = dynamic(0x565C72, 0xDBDCDF)
    static let card = dynamic(0xF1F2F7, 0x2C3244)
    static let cardBorder = dynamic(0xE4E5EA, 0x373C4D)
    static let cardText = dynamic(0x505872, 0xC8CAD3)
    static let box = dynamic(0xDCDCDC, 0xE5E5E5)
    static let rule = dynamic(0xE4E5EA, 0x373D4F)
    static let nameField = dynamic(0xFFFFFF, 0x000000)
    static let later = dynamic(0xFFFFFF, 0x302F63)
    static let laterBorder = dynamic(0xDCDCDC, 0x5C59A8)
    static let disabled = dynamic(0xE9EBFD, 0x1C1D4F)
    static let quit = Color(nsColor: NSColor(displayP3Red: 0.843, green: 0.282, blue: 0.027, alpha: 1))
    static let listRule = Color(nsColor: NSColor(white: 0.9, alpha: 1))
    static let listText = Color(nsColor: NSColor(white: 0.153, alpha: 1))
    static let listAccent = Color(nsColor: NSColor(srgbRed: 0.192, green: 0.22, blue: 0.988, alpha: 1))
    static let diaTile = Color(nsColor: NSColor(srgbRed: 0.173, green: 0.475, blue: 0.894, alpha: 1))
    static let firefoxTile = Color(nsColor: NSColor(srgbRed: 0.949, green: 0.639, blue: 0.792, alpha: 1))
    static let title = dynamic(0x212429, 0xFFFFFF)
    static let dropTarget = dynamic(0xE0E1FF, 0x191B4C)
    static let dropTargetBorder = dynamic(0x2C33E1, 0x3239FB)
    static let completed = Color(nsColor: NSColor(srgbRed: 0.773, green: 0.898, blue: 0.753, alpha: 1))
    static let completedInk = Color(nsColor: NSColor(srgbRed: 0.243, green: 0.659, blue: 0.18, alpha: 1))
    static let dropTargetError = Color(nsColor: NSColor(srgbRed: 0.788, green: 0.2, blue: 0.2, alpha: 1))
    static let help = Color(nsColor: NSColor(white: 0.518, alpha: 1))
    static let key = dynamic(
        color(0x2C33E1), NSColor(displayP3Red: 0.522, green: 0.533, blue: 0.969, alpha: 1))
    static let stepNumber = dynamic(0x2C33E1, 0xFFFFFF)

    private static func color(_ hex: UInt32) -> NSColor {
        NSColor(
            srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }

    private static func dynamic(_ light: UInt32, _ dark: UInt32) -> Color { dynamic(color(light), color(dark)) }

    private static func dynamic(_ light: NSColor, _ dark: NSColor) -> Color {
        Color(
            nsColor: NSColor(name: nil) { appearance in
                appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            })
    }
}

struct ImportButton: View {
    let title: String
    var primary = true
    var isEnabled = true
    var hasKey = true
    let action: () -> Void

    var body: some View {
        DialogButtonView(
            title: title, kind: primary ? .primary : hasKey ? .cancel : .auxiliary, isEnabled: isEnabled,
            fillColor: primary ? (isEnabled ? ImportColor.accent : ImportColor.disabled) : ImportColor.later,
            borderColor: primary ? .clear : ImportColor.laterBorder, showsKeyHint: false, height: 37, action: action)
    }
}

struct ImportCloseButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark").font(.system(size: 14, weight: .medium)).foregroundStyle(ImportColor.note)
                .frame(width: 16, height: 16).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close")
    }
}

struct ImportRadio: View {
    let isOn: Bool

    var body: some View {
        Circle().fill(.white).frame(width: 18, height: 18)
            .overlay { if isOn { Circle().fill(ImportColor.accent).frame(width: 8, height: 8) } }
            .overlay(
                Circle().strokeBorder(
                    isOn ? ImportColor.accent : Color(nsColor: NSColor(white: 0.75, alpha: 1)), lineWidth: isOn ? 2 : 1)
            )
    }
}

struct ImportCheck: View {
    let isOn: Bool
    var ring = Color(nsColor: NSColor(white: 0.75, alpha: 1))

    var body: some View {
        ZStack {
            Circle().fill(isOn ? ImportColor.listAccent : .white)
            Circle().strokeBorder(isOn ? ImportColor.listAccent : ring, lineWidth: 1.25)
            if isOn { Image(systemName: "checkmark").font(.system(size: 9, weight: .bold)).foregroundStyle(.white) }
        }
        .frame(width: 17, height: 17)
    }
}

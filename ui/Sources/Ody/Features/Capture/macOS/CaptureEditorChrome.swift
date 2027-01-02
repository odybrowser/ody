import OdyDomain
import SwiftUI

extension WindowTheme.PrimaryColorPalette {
    var captureSurface: Color { shadedDark.opacity(0.15).over(.black).color }
    var captureActive: Color { midTone.opacity(0.53).over(shadedDark).opacity(0.69).over(.black).color }
}

extension View {
    func captureChip(_ palette: WindowTheme.PrimaryColorPalette) -> some View {
        foregroundStyle(palette.tintedLight.color).padding(4)
            .background(palette.captureSurface, in: RoundedRectangle(cornerRadius: 8))
    }
}

struct CaptureStripButton: View {
    let title: String
    let symbol: String
    var isActive = false
    var width: CGFloat = 36
    let palette: WindowTheme.PrimaryColorPalette
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: width < 30 ? 10 : 17, weight: .medium))
                .frame(width: width, height: 36)
                .background(isActive ? palette.captureActive : .clear, in: RoundedRectangle(cornerRadius: 6))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel(title).accessibilityAddTraits(isActive ? .isSelected : [])
        .odyToolTip(title)
    }
}

struct CaptureStripDivider: View {
    var body: some View {
        Rectangle().fill(.white.opacity(0.16)).frame(width: 1, height: 22).padding(.horizontal, 4)
            .accessibilityHidden(true)
    }
}

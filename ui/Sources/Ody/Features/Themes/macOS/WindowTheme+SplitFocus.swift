import OdyDomain
import SwiftUI

extension WindowTheme {
    func splitViewFocusColor(dark: Bool) -> Color {
        let palette = primaryColorPalette
        return (dark ? palette.shaded : palette.shadedDark).color
    }
}

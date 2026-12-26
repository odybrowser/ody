import OdyApplication
import OdyDomain

package protocol ThemeColorConversion {
    func editorColor(_ color: ThemeColor) -> EditorColor
    func themeColor(_ color: EditorColor) -> ThemeColor
    func palette(key: EditorColor) -> WindowTheme.PrimaryColorPalette
}

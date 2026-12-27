import Foundation
import OdyApplication
import OdyIdentity

@MainActor
final class OtherWindows {
    var tearOff: (ContentID) -> Void = { _ in }
    var open: (URL) -> Void = { _ in }
    var openIncognito: (URL, ProfileID) -> Void = { _, _ in }
    var openLittle: (LittleBrowserEntryPoint, ProfileID?) -> Void = { _, _ in }
    var regular: (SpaceID) -> WindowScope? = { _ in nil }
    var own: () -> WindowScope? = { nil }
}

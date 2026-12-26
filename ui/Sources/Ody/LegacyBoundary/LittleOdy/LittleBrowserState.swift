import Foundation
import OdyApplication

struct LittleBrowserState: Codable {
    enum ModalState: Codable { case initial, presented }

    var session: LittleBrowserSession
    var profile: UUID
    var shouldShowProfileIndicators: Bool
    var modalState: ModalState
    var downloads = LittleBrowserDownloads()

    var isPresented: Bool { modalState == .presented }
}

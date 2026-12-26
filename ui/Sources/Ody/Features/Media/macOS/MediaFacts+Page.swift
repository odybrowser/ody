import Foundation
import ODK
import OdyApplication

extension Page {
    var mediaFacts: MediaFacts {
        let state = mediaSession.state
        let content: MediaContent? =
            switch state?.contentType {
            case .audioOnly: .audioOnly
            case .audioVideo: .audioVideo
            case .videoOnly: .videoOnly
            case nil: nil
            }
        return MediaFacts(
            address: url, isRecording: isRecording, isMuted: isMuted, isAudible: isAudible,
            isPlaying: state?.status == .active, content: content)
    }
}

enum AutomaticPictureInPicture {
    static let key = "autoPipGloballyDisabled"

    static var isDisabled: Bool { UserDefaults.standard.bool(forKey: key) }
}

import Foundation

package enum MediaContent: Sendable {
    case audioOnly, audioVideo, videoOnly
}

package struct MediaFacts: Sendable {
    package var address: URL?
    package var isRecording: Bool
    package var isMuted: Bool
    package var isAudible: Bool
    package var isPlaying: Bool
    package var content: MediaContent?

    package init(
        address: URL?, isRecording: Bool, isMuted: Bool, isAudible: Bool, isPlaying: Bool, content: MediaContent?
    ) {
        self.address = address
        self.isRecording = isRecording
        self.isMuted = isMuted
        self.isAudible = isAudible
        self.isPlaying = isPlaying
        self.content = content
    }
}

package struct MediaTargeting: Sendable {
    package var configuration = PictureInPictureConfiguration()

    package init() {}

    package func canAutoManage(_ address: URL?, globallyDisabled: Bool, siteBlocks: Bool) -> Bool {
        if let address, configuration.disallows(address) { return false }
        return !globallyDisabled && !siteBlocks
    }

    package func showsPictureInPicture(_ facts: MediaFacts, isPresented: Bool, isActive: Bool) -> Bool {
        if facts.isRecording { return !isPresented }
        guard facts.isPlaying else { return false }
        switch facts.content {
        case .audioOnly: return isActive
        case .audioVideo: break
        case .videoOnly, nil: return false
        }
        if isPresented || facts.isMuted { return false }
        guard let address = facts.address else { return true }
        return configuration.activatesWhenInaudible(address) || facts.isAudible
    }

    package func effect(_ facts: MediaFacts, isPresented: Bool, isActive: Bool, requesting: Bool)
        -> PictureInPictureEffect
    {
        let shows = showsPictureInPicture(facts, isPresented: isPresented, isActive: isActive)
        if shows, !isActive { return requesting ? .request : .none }
        if !shows, isActive { return .exit }
        if requesting, !isPresented, !isActive, !facts.isMuted, let address = facts.address,
            configuration.activatesWhenInaudible(address)
        {
            return .requestInaudible
        }
        return .none
    }

    package func mediaControls(_ facts: MediaFacts, isPresented: Bool, recordingTray: Bool) -> MediaControlsType? {
        if facts.isRecording { return recordingTray && !isPresented ? .recording : nil }
        guard facts.isPlaying, !isPresented, !facts.isMuted else { return nil }
        return facts.content == .audioOnly || facts.content == .audioVideo ? .audioVideo : nil
    }

    package func canOpenPictureInPicture(_ facts: MediaFacts) -> Bool {
        guard facts.content == .audioVideo else { return false }
        return facts.address.map { !configuration.disallows($0) } ?? true
    }
}

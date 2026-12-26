package enum PictureInPictureState: Sendable {
    case pendingActive, active, pendingHidden, hidden, pendingRemoved, removed
    case userRequestedClose, userRequestedMinimize, userClosed, closeFailed, requestFailed

    package var isActive: Bool { self == .pendingActive || self == .active }
    package var canShowMediaControls: Bool { self == .hidden || self == .requestFailed }
}

package enum MediaControlsType: Sendable {
    case audioVideo, recording
}

package enum PictureInPictureEffect: Sendable {
    case request, requestInaudible, exit, none
}

package enum PictureInPictureAction: String, Sendable, Codable {
    case backToTab, minimize, close
}

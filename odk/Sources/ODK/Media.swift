import AppKit
import Observation

/// A page's media as the engine plays it, as ArcCore's `ArcWebContentsMediaSession`. Observable.
@MainActor
public protocol MediaSession: AnyObject, Observable {
    /// Nil while the page has no media session.
    var state: MediaSessionState? { get }
    /// Where the media is as this is read, as ArcCore's `position`. Not observed; nil while the media has reported
    /// none.
    var position: MediaPosition? { get }
    /// As ADK's `playMediaSession` and `pauseMediaSession`: every player of the session, as the system's media keys.
    func play()
    func pause()
    /// As ADK's track calls: the page's own `nexttrack` and `previoustrack` handlers run.
    func playNextTrack()
    func playPreviousTrack()
    /// As ADK's `setVolume`: the page's media take the volume, from 0 to 1, as its script would set it.
    func setVolume(_ volume: Double)
    /// As ArcCore's `seekTo:`, in whole seconds: the page's `seekto` handler takes it, or its players seek.
    func seek(toSeconds seconds: Int)
    /// As ADK's `toggleMicrophone` and `toggleCamera`: the page's own handler runs, and the devices are left alone.
    func toggleMicrophone()
    func toggleCamera()
    /// Asks the engine to show the page's video in picture-in-picture; the page's `pictureInPicture` events follow.
    /// False when the engine refuses: the page has such a video already, or no media session that can enter
    /// picture-in-picture. Whether the media plays is the app's check, as in Arc.
    @discardableResult func requestPictureInPicture() -> Bool
    /// Requests the sole playing video when muted from the start and left out of the media session.
    func requestPictureInPictureForMutedVideo() -> Bool
    /// Ends picture-in-picture and pauses the video or leaves it playing in the page, as ArcCore's
    /// `exitPictureInPicture:`. False when the page has no picture-in-picture video.
    @discardableResult func exitPictureInPicture(pausing: Bool) -> Bool
}

/// As ADK's `MediaSessionState` and `MediaContentType`.
public struct MediaSessionState: Sendable, Equatable {
    public enum Status: Sendable {
        case active, ducking, suspended, inactive
    }

    public enum ContentType: Sendable {
        case audioOnly, videoOnly, audioVideo
    }

    public var status: Status
    /// Nil while the engine can't tell.
    public var contentType: ContentType?
    /// The page handles the action.
    public var hasNextTrack: Bool
    public var hasPreviousTrack: Bool
    /// The page muted its media, which is not the tab's mute.
    public var isMuted: Bool
    /// The media's own volume as the page has it, from 0 to 1.
    public var volume: Double
    /// What a call's page declares, which is not what the devices do: it handles the toggle, and it reports the
    /// device active.
    public var canToggleMicrophone: Bool
    public var canToggleCamera: Bool
    public var isMicrophoneOn: Bool
    public var isCameraOn: Bool

    public init(
        status: Status, contentType: ContentType?, hasNextTrack: Bool = false, hasPreviousTrack: Bool = false,
        isMuted: Bool = false, volume: Double = 1, canToggleMicrophone: Bool = false, canToggleCamera: Bool = false,
        isMicrophoneOn: Bool = false, isCameraOn: Bool = false
    ) {
        self.status = status
        self.contentType = contentType
        self.hasNextTrack = hasNextTrack
        self.hasPreviousTrack = hasPreviousTrack
        self.isMuted = isMuted
        self.volume = volume
        self.canToggleMicrophone = canToggleMicrophone
        self.canToggleCamera = canToggleCamera
        self.isMicrophoneOn = isMicrophoneOn
        self.isCameraOn = isCameraOn
    }
}

/// As ArcCore's `ArcMediaPosition`, in seconds.
public struct MediaPosition: Sendable, Equatable {
    public var currentTime: TimeInterval
    /// Infinite for a live stream.
    public var duration: TimeInterval
    public var playbackRate: Double
    public var endOfMedia: Bool

    public init(currentTime: TimeInterval, duration: TimeInterval, playbackRate: Double = 1, endOfMedia: Bool = false) {
        self.currentTime = currentTime
        self.duration = duration
        self.playbackRate = playbackRate
        self.endOfMedia = endOfMedia
    }
}

/// As ADK's `PiPPlaybackState`.
public enum PictureInPicturePlaybackState: Sendable {
    case playing, paused, endOfVideo
}

/// As ADKClient's `WebContentPiPAction`.
public enum PictureInPictureEvent: Sendable {
    /// The page's video went to picture-in-picture; `show` follows.
    case created(PictureInPictureController)
    case show
    /// Picture-in-picture ended, by the app's exit or the page's. `show` may follow again for the same controller.
    case hide
    case close
    /// The video's natural size.
    case resolutionChanged(CGSize)
    case destroyed
    case playbackStateChanged(PictureInPicturePlaybackState)
    /// Whether the engine would show a play button: not for a stream or a live video the page doesn't handle.
    case playPauseVisibilityChanged(Bool)
}

/// As ArcCore's `ArcWebContentsMediaSessionPiPController`.
@MainActor
public final class PictureInPictureController {
    /// Draws the video at whatever size it is given. The engine's until `destroyed`; attach it while it is shown.
    public let view: NSView
    /// The video element's bounds in its page.
    public let sourceBounds: CGRect

    public init(view: NSView, sourceBounds: CGRect) {
        self.view = view
        self.sourceBounds = sourceBounds
    }
}

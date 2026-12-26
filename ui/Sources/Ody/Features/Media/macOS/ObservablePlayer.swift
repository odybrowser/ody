import Foundation
import ODK
import OdyApplication

@MainActor
@Observable
final class ObservablePlayer {
    private(set) var playing: Bool {
        didSet { restartTimer() }
    }
    private(set) var duration: TimeInterval = 0
    private(set) var playbackTime: TimeInterval = 0
    var showPlaybackControls: Bool
    var scrubSpeed: Int?
    let playPauseEnabled: Bool
    let scrubEnabled: Bool
    let skipButtonEnabled: Bool

    @ObservationIgnored private let session: any MediaSession
    @ObservationIgnored private var timer: Timer?

    init(
        session: any MediaSession, playbackState: PictureInPicturePlaybackState?, showPlaybackControls: Bool,
        attributes: Set<PictureInPictureConfiguration.CustomAttribute>
    ) {
        self.session = session
        self.showPlaybackControls = showPlaybackControls
        playing = playbackState == .playing
        playPauseEnabled = !attributes.contains(.disablePlayButton)
        scrubEnabled = !attributes.contains(.disableScrubButton)
        skipButtonEnabled = !attributes.contains(.disableSkipButton)
        if let position = session.position {
            duration = position.duration
            playbackTime = position.currentTime
        }
        session.play()
        restartTimer()
    }

    func invalidate() {
        timer?.invalidate()
    }

    func playbackStateChanged(_ state: PictureInPicturePlaybackState) {
        switch state {
        case .playing: playing = true
        case .paused: playing = false
        case .endOfVideo:
            seek(to: 0)
            playing = false
        }
        if let position = session.position { duration = position.duration }
        restartTimer()
    }

    func togglePlayPause() {
        if playing {
            session.pause()
            timer?.invalidate()
        } else {
            session.play()
        }
    }

    func skip(by seconds: TimeInterval) {
        let time = min(duration, max(0, playbackTime + seconds))
        if time == duration { playing = false }
        seek(to: time)
        restartTimer()
    }

    func seek(to time: TimeInterval) {
        guard !time.isNaN, duration.isFinite else { return }
        playbackTime = min(max(time, 0), duration)
        session.seek(toSeconds: Int(playbackTime))
    }

    func beginScrubbing() -> Bool {
        defer { playing = false }
        return playing
    }

    func endScrubbing(wasPlaying: Bool) {
        if wasPlaying { playing = true }
    }

    private func restartTimer() {
        timer?.invalidate()
        guard playing else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.playing, let position = self.session.position else { return }
                self.playbackTime = position.currentTime
            }
        }
    }
}

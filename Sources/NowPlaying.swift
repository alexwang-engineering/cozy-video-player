import AVFoundation
import MediaPlayer

/// The keyboard's play/pause key, AirPods and Control Center's Now Playing control the video,
/// and Now Playing shows its name and how far it has got.
final class NowPlaying {
    private let player: AVPlayer
    private weak var root: RootView?
    private var observations: [NSKeyValueObservation] = []
    private var jumpObserver: NSObjectProtocol?

    init(player: AVPlayer, root: RootView) {
        self.player = player
        self.root = root
        let commands = MPRemoteCommandCenter.shared()
        commands.togglePlayPauseCommand.addTarget(handler: handle { $0.togglePlay() })
        commands.playCommand.addTarget(handler: handle { if $0.player.rate == 0 { $0.togglePlay() } })
        commands.pauseCommand.addTarget(handler: handle { if $0.player.rate != 0 { $0.togglePlay() } })
        commands.skipForwardCommand.preferredIntervals = [NSNumber(value: Playback.skipSeconds)]
        commands.skipForwardCommand.addTarget(handler: handle { $0.skipForward() })
        commands.skipBackwardCommand.preferredIntervals = [NSNumber(value: Playback.skipSeconds)]
        commands.skipBackwardCommand.addTarget(handler: handle { $0.skipBack() })
        commands.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let self, self.root?.hasVideo == true, let event = event as? MPChangePlaybackPositionCommandEvent else {
                return .noActionableNowPlayingItem
            }
            self.player.seek(to: CMTime(seconds: event.positionTime, preferredTimescale: 600))
            return .success
        }
        let update: (AVPlayer, Any) -> Void = { [weak self] _, _ in DispatchQueue.main.async { self?.update() } }
        observations = [
            player.observe(\.timeControlStatus, changeHandler: update),
            player.observe(\.rate, changeHandler: update),
            player.observe(\.currentItem?.status, changeHandler: update),
        ]
        jumpObserver = NotificationCenter.default.addObserver(forName: AVPlayerItem.timeJumpedNotification, object: nil, queue: .main) { [weak self] note in
            if (note.object as? AVPlayerItem) === self?.player.currentItem { self?.update() }
        }
    }

    deinit {
        if let jumpObserver { NotificationCenter.default.removeObserver(jumpObserver) }
    }

    private func handle(_ action: @escaping (RootView) -> Void) -> (MPRemoteCommandEvent) -> MPRemoteCommandHandlerStatus {
        { [weak self] _ in
            // the menus' actions touch AppKit, so they run on the main thread whichever thread asks
            let run = { () -> MPRemoteCommandHandlerStatus in
                guard let root = self?.root, root.hasVideo else { return .noActionableNowPlayingItem }
                action(root)
                return .success
            }
            return Thread.isMainThread ? run() : DispatchQueue.main.sync(execute: run)
        }
    }

    private func update() {
        let center = MPNowPlayingInfoCenter.default()
        guard let url = root?.currentURL, let item = player.currentItem, item.status == .readyToPlay else {
            center.nowPlayingInfo = nil
            center.playbackState = .stopped
            return
        }
        let playing = player.timeControlStatus != .paused
        center.nowPlayingInfo = Self.info(title: url.deletingPathExtension().lastPathComponent,
                                          position: player.currentTime().seconds,
                                          duration: item.duration.seconds,
                                          rate: playing ? Double(player.rate) : 0)
        center.playbackState = playing ? .playing : .paused
    }

    /// What Now Playing shows: the name, how far in, how long, and the rate it moves at.
    static func info(title: String, position: Double, duration: Double, rate: Double) -> [String: Any] {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: title,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: position.isFinite ? max(0, position) : 0,
            MPNowPlayingInfoPropertyPlaybackRate: rate,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.video.rawValue,
        ]
        if duration.isFinite && duration > 0 { info[MPMediaItemPropertyPlaybackDuration] = duration }
        return info
    }
}

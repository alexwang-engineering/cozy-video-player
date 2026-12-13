import Cocoa
import AVKit
import AVFoundation

/// The whole window: the painted room, the player in its frame and the text around it.
final class CozyRootView: NSView {
    let player = AVPlayer()
    private let playerView = AVPlayerView()
    private let frameView = NSView()
    private let titleLabel = NSTextField(labelWithString: "Cozy Video Player")
    private let subtitleLabel = NSTextField(labelWithString: "A quiet room for watching a video from your Mac.")
    private let statusLabel = NSTextField(labelWithString: "Nothing leaves this Mac: the player only opens files you choose.")
    private let openButton = NSButton(title: "Open another…", target: nil, action: nil)
    private let emptyTitle = NSTextField(labelWithString: "Drop a video here")
    private let emptyHint = NSTextField(wrappingLabelWithString: "MP4, MOV and M4V work best.")
    private let emptyButton = NSButton(title: "Choose a video…", target: nil, action: nil)
    private let emptyStack = NSStackView()

    private let resume = ResumeStore()
    private let recent = RecentFiles()
    private(set) var currentURL: URL?
    private(set) var speed: Float = 1.0
    private var statusObservation: NSKeyValueObservation?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var dropHighlighted = false { didSet { applyColours() } }

    var hasVideo: Bool { currentURL != nil }
    private var isEvening: Bool { effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        build()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        build()
    }

    deinit {
        if let timeObserver { player.removeTimeObserver(timeObserver) }
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
    }

    // MARK: Layout

    private static func serif(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont {
        let base = NSFont.systemFont(ofSize: size, weight: weight)
        guard let descriptor = base.fontDescriptor.withDesign(.serif) else { return base }
        return NSFont(descriptor: descriptor, size: size) ?? base
    }

    private func build() {
        wantsLayer = true
        registerForDraggedTypes([.fileURL])

        titleLabel.font = Self.serif(30, .semibold)
        titleLabel.lineBreakMode = .byTruncatingMiddle
        subtitleLabel.font = .systemFont(ofSize: 14)
        statusLabel.font = .systemFont(ofSize: 13)
        statusLabel.lineBreakMode = .byTruncatingTail
        statusLabel.setAccessibilityLabel("Status")

        openButton.bezelStyle = .rounded
        openButton.controlSize = .large
        openButton.target = self
        openButton.action = #selector(openVideoPanel)
        openButton.isHidden = true

        frameView.wantsLayer = true
        // The frame is always dark, so the controls inside it use the dark look in the daytime room too.
        frameView.appearance = NSAppearance(named: .darkAqua)
        frameView.layer?.cornerRadius = 20
        frameView.layer?.borderWidth = 1

        playerView.player = player
        playerView.controlsStyle = .floating
        playerView.videoGravity = .resizeAspect
        playerView.allowsPictureInPicturePlayback = true
        playerView.wantsLayer = true
        playerView.layer?.cornerRadius = 12
        playerView.layer?.masksToBounds = true
        playerView.isHidden = true

        emptyTitle.font = Self.serif(24, .semibold)
        emptyTitle.textColor = Palette.rgb(0xF6E9D2)
        emptyHint.font = .systemFont(ofSize: 13)
        emptyHint.textColor = Palette.rgb(0xF6E9D2, 0.72)
        emptyHint.alignment = .center
        emptyHint.maximumNumberOfLines = 3
        emptyHint.preferredMaxLayoutWidth = 460
        emptyButton.bezelStyle = .rounded
        emptyButton.controlSize = .large
        emptyButton.target = self
        emptyButton.action = #selector(openVideoPanel)
        emptyStack.orientation = .vertical
        emptyStack.alignment = .centerX
        emptyStack.spacing = 10
        emptyStack.setViews([emptyTitle, emptyHint, emptyButton], in: .center)
        emptyStack.setCustomSpacing(18, after: emptyHint)

        for view in [titleLabel, subtitleLabel, frameView, statusLabel, openButton] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        for view in [playerView, emptyStack] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            frameView.addSubview(view)
        }

        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 34),
            titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: 34),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -350),
            subtitleLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 6),
            subtitleLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -350),

            frameView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 34),
            frameView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -34),
            frameView.topAnchor.constraint(equalTo: topAnchor, constant: 156),
            frameView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -78),

            playerView.leadingAnchor.constraint(equalTo: frameView.leadingAnchor, constant: 10),
            playerView.trailingAnchor.constraint(equalTo: frameView.trailingAnchor, constant: -10),
            playerView.topAnchor.constraint(equalTo: frameView.topAnchor, constant: 10),
            playerView.bottomAnchor.constraint(equalTo: frameView.bottomAnchor, constant: -10),

            emptyStack.centerXAnchor.constraint(equalTo: frameView.centerXAnchor),
            emptyStack.centerYAnchor.constraint(equalTo: frameView.centerYAnchor),
            emptyStack.widthAnchor.constraint(lessThanOrEqualTo: frameView.widthAnchor, constant: -60),
            emptyHint.widthAnchor.constraint(lessThanOrEqualToConstant: 460),

            openButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -34),
            openButton.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -22),
            statusLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 34),
            statusLabel.centerYAnchor.constraint(equalTo: openButton.centerYAnchor),
            statusLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -320),
        ])

        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 5, preferredTimescale: 600), queue: .main) { [weak self] _ in
            self?.rememberPosition()
        }
        applyColours()
    }

    private func applyColours() {
        let palette = Palette.current(evening: isEvening)
        titleLabel.textColor = palette.ink
        subtitleLabel.textColor = palette.softInk
        statusLabel.textColor = palette.softInk
        frameView.layer?.backgroundColor = palette.frame.cgColor
        frameView.layer?.borderColor = (dropHighlighted ? Palette.rgb(0xFFC56B) : palette.frameEdge).cgColor
        frameView.layer?.borderWidth = dropHighlighted ? 3 : 1
        needsDisplay = true
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyColours()
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        RoomPainter.paint(in: bounds, evening: isEvening)
    }

    // MARK: Opening a video

    @objc func openVideoPanel() {
        let panel = NSOpenPanel()
        panel.title = "Choose a video"
        panel.prompt = "Open"
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = VideoKind.all.sorted().compactMap { UTType(filenameExtension: $0) }
        if panel.runModal() == .OK, let url = panel.url { loadVideo(url) }
    }

    func loadVideo(_ url: URL) {
        guard url.isFileURL else {
            say("This player only opens files that are on your Mac.")
            return
        }
        guard VideoKind.isVideo(url) else {
            say("“\(url.lastPathComponent)” is not a video this player knows. Try an MP4, MOV or M4V file.")
            return
        }
        guard FileManager.default.isReadableFile(atPath: url.path) else {
            say("“\(url.lastPathComponent)” could not be found. It may have been moved or deleted.")
            return
        }

        rememberPosition()
        currentURL = url
        recent.note(url)

        let item = AVPlayerItem(url: url)
        statusObservation = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            DispatchQueue.main.async { self?.itemStatusChanged(item) }
        }
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = NotificationCenter.default.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main) { [weak self] _ in
            self?.videoFinished()
        }
        player.replaceCurrentItem(with: item)

        emptyStack.isHidden = true
        playerView.isHidden = false
        openButton.isHidden = false
        titleLabel.stringValue = url.deletingPathExtension().lastPathComponent
        subtitleLabel.stringValue = "Space pauses. The arrow keys skip 10 seconds and change the volume."
        window?.title = url.lastPathComponent
        say("Opening \(url.lastPathComponent)…")
    }

    private func itemStatusChanged(_ item: AVPlayerItem) {
        guard item === player.currentItem, let url = currentURL else { return }
        switch item.status {
        case .readyToPlay:
            if let position = resume.position(for: url) {
                player.seek(to: CMTime(seconds: position, preferredTimescale: 600))
                say("Carried on from \(formatTime(position)), where you stopped last time.")
            } else {
                say("Playing \(url.lastPathComponent).")
            }
            player.rate = speed
        case .failed:
            let needsDecoder = VideoKind.mayWork.contains(url.pathExtension.lowercased())
            showEmpty(title: "This video could not be played",
                      hint: needsDecoder
                        ? "macOS cannot read what is inside this \(url.pathExtension.uppercased()) file. MP4, MOV and M4V files work best."
                        : "The file may be damaged or unfinished. Try another video.")
            say("Could not play \(url.lastPathComponent).")
        default:
            break
        }
    }

    private func videoFinished() {
        if let url = currentURL { resume.forget(url) }
        say("Finished. Press Space to watch it again, or open another video.")
    }

    private func showEmpty(title: String, hint: String) {
        statusObservation = nil
        player.replaceCurrentItem(with: nil)
        currentURL = nil
        playerView.isHidden = true
        emptyTitle.stringValue = title
        emptyHint.stringValue = hint
        emptyStack.isHidden = false
        openButton.isHidden = true
        titleLabel.stringValue = "Cozy Video Player"
        subtitleLabel.stringValue = "A quiet room for watching a video from your Mac."
        window?.title = "Cozy Video Player"
    }

    /// Saves where the current video is, so it can carry on from there next time.
    func rememberPosition() {
        guard let url = currentURL, let item = player.currentItem, item.status == .readyToPlay else { return }
        resume.save(position: player.currentTime().seconds, duration: item.duration.seconds, for: url)
    }

    private func say(_ message: String) {
        statusLabel.stringValue = message
    }

    // MARK: Playback commands (used by the Playback menu and its keys)

    @objc func togglePlay() {
        guard let item = player.currentItem else { return }
        if player.rate == 0 {
            let duration = item.duration.seconds
            if duration.isFinite, player.currentTime().seconds >= duration - 0.5 { player.seek(to: .zero) }
            player.rate = speed
            say("Playing.")
        } else {
            player.pause()
            rememberPosition()
            say("Paused at \(formatTime(player.currentTime().seconds)).")
        }
    }

    func skip(by seconds: Double) {
        guard let item = player.currentItem else { return }
        let target = Playback.skipTarget(from: player.currentTime().seconds, by: seconds, duration: item.duration.seconds)
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        say("\(seconds < 0 ? "Back" : "Forward") to \(formatTime(target)).")
    }

    @objc func skipBack() { skip(by: -Playback.skipSeconds) }
    @objc func skipForward() { skip(by: Playback.skipSeconds) }

    func changeVolume(up: Bool) {
        player.isMuted = false
        player.volume = Playback.steppedVolume(player.volume, up: up)
        say("Volume \(Int((player.volume * 100).rounded()))%.")
    }

    @objc func volumeUp() { changeVolume(up: true) }
    @objc func volumeDown() { changeVolume(up: false) }

    func setSpeed(_ newSpeed: Float) {
        speed = newSpeed
        if player.rate != 0 { player.rate = newSpeed }
        say("Speed: \(Playback.speedLabel(newSpeed)).")
    }

    // MARK: Drag and drop

    private func droppedVideo(_ pasteboard: NSPasteboard) -> URL? {
        let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]
        return urls?.first(where: VideoKind.isVideo)
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        let accepted = droppedVideo(sender.draggingPasteboard) != nil
        dropHighlighted = accepted
        return accepted ? .copy : []
    }

    override func draggingExited(_ sender: NSDraggingInfo?) { dropHighlighted = false }
    override func draggingEnded(_ sender: NSDraggingInfo) { dropHighlighted = false }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        dropHighlighted = false
        guard let url = droppedVideo(sender.draggingPasteboard) else {
            say("That is not a video this player knows. Try an MP4, MOV or M4V file.")
            return false
        }
        loadVideo(url)
        return true
    }

    // MARK: Picture of the window (for the README)

    /// Draws this view into a PNG without showing a window.
    func pngSnapshot() -> Data? {
        layoutSubtreeIfNeeded()
        guard let rep = bitmapImageRepForCachingDisplay(in: bounds) else { return nil }
        cacheDisplay(in: bounds, to: rep)
        return rep.representation(using: .png, properties: [:])
    }
}

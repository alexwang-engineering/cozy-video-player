import Cocoa
import AVKit
import AVFoundation

/// The whole window: the painted room, the screen in its frame, and everything that happens on it.
final class CozyRootView: NSView {
    let player = AVPlayer()
    private let canvas = RoomCanvas()
    private let dimView = NSView()
    private let glowView = GlowView()
    private let frameView = NSView()
    private let playerView = AVPlayerView()
    private let subtitleText = NSTextField(wrappingLabelWithString: "")
    private let nextUp = NextUpPanel()
    private let shelf = ShelfView()
    private let titleLabel = NSTextField(labelWithString: "Cozy Video Player")
    private let subtitleLabel = NSTextField(labelWithString: "")
    private let statusLabel = NSTextField(labelWithString: "")
    private let openButton = NSButton(title: "Open another…", target: nil, action: nil)

    // The start screen inside the frame
    private let startStack = NSStackView()
    private let messageTitle = NSTextField(labelWithString: "")
    private let messageHint = NSTextField(wrappingLabelWithString: "")
    private let chooseButton = NSButton(title: "Choose a video…", target: nil, action: nil)

    private let resume = ResumeStore()
    private let recent = RecentFiles()
    private let ambient = AmbientSampler()
    private(set) var currentURL: URL?
    private(set) var speed: Float = 1.0
    private(set) var subtitleFile: URL?
    private var cues: [SubtitleCue] = []
    private var frameInsets: [NSLayoutConstraint] = []
    private var subtitleBottom: NSLayoutConstraint!
    private var statusObservation: NSKeyValueObservation?
    private var playingObservation: NSKeyValueObservation?
    private var clockObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var idleTimer: Timer?
    private var chromeShown = true
    private var dropHighlighted = false { didSet { applyColours() } }
    private var isFullScreen = false

    var hasVideo: Bool { currentURL != nil }
    private var isPlaying: Bool { player.timeControlStatus != .paused }
    private var isEvening: Bool { effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua }
    private var roomDimmed: Bool { hasVideo && isPlaying && Prefs.flag(Prefs.dimRoom) && !isFullScreen }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        build()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    deinit {
        if let clockObserver { player.removeTimeObserver(clockObserver) }
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
    }

    // MARK: Building the window

    private func build() {
        wantsLayer = true
        registerForDraggedTypes([.fileURL])

        dimView.wantsLayer = true
        dimView.layer?.backgroundColor = NSColor.black.cgColor
        dimView.alphaValue = 0

        titleLabel.font = CozyType.serif(30, .semibold)
        titleLabel.lineBreakMode = .byTruncatingMiddle
        subtitleLabel.font = .systemFont(ofSize: 14)
        subtitleLabel.lineBreakMode = .byTruncatingTail
        statusLabel.font = .systemFont(ofSize: 13)
        statusLabel.lineBreakMode = .byTruncatingTail
        statusLabel.setAccessibilityLabel("Status")
        openButton.bezelStyle = .rounded
        openButton.controlSize = .large
        openButton.target = self
        openButton.action = #selector(openVideoPanel)
        openButton.isHidden = true

        frameView.wantsLayer = true
        frameView.layer?.cornerRadius = 20
        // The frame is always dark, so the controls in it use the dark look in the daytime room too.
        frameView.appearance = NSAppearance(named: .darkAqua)

        playerView.player = player
        playerView.controlsStyle = .floating
        playerView.videoGravity = .resizeAspect
        playerView.allowsPictureInPicturePlayback = true
        playerView.wantsLayer = true
        playerView.layer?.cornerRadius = 12
        playerView.layer?.masksToBounds = true
        playerView.isHidden = true

        subtitleText.alignment = .center
        subtitleText.maximumNumberOfLines = 3
        subtitleText.isHidden = true

        messageTitle.font = CozyType.serif(24, .semibold)
        messageTitle.textColor = Palette.rgb(0xF6E9D2)
        messageHint.font = .systemFont(ofSize: 13)
        messageHint.textColor = Palette.rgb(0xF6E9D2, 0.75)
        messageHint.alignment = .center
        messageHint.maximumNumberOfLines = 3
        chooseButton.bezelStyle = .rounded
        chooseButton.controlSize = .large
        chooseButton.target = self
        chooseButton.action = #selector(openVideoPanel)
        startStack.orientation = .vertical
        startStack.alignment = .centerX
        startStack.spacing = 10
        startStack.setViews([shelf, messageTitle, messageHint, chooseButton], in: .center)
        startStack.setCustomSpacing(28, after: shelf)
        startStack.setCustomSpacing(18, after: messageHint)

        shelf.onOpen = { [weak self] path in self?.loadVideo(URL(fileURLWithPath: path)) }
        shelf.onRemove = { [weak self] path in
            guard let self else { return }
            self.resume.forget(URL(fileURLWithPath: path))
            Thumbnails.forget(path: path)
            self.showStart()
        }
        nextUp.onPlay = { [weak self] in self?.playNextEpisode() }
        nextUp.onCancel = { [weak self] in self?.say("Finished. Press Space to watch it again, or open another video.") }

        for view in [canvas, dimView, glowView, titleLabel, subtitleLabel, statusLabel, openButton, frameView] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        for view in [playerView, subtitleText, startStack, nextUp] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            frameView.addSubview(view)
        }

        frameInsets = [
            frameView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 34),
            trailingAnchor.constraint(equalTo: frameView.trailingAnchor, constant: 34),
            frameView.topAnchor.constraint(equalTo: topAnchor, constant: 156),
            bottomAnchor.constraint(equalTo: frameView.bottomAnchor, constant: 78),
        ]
        subtitleBottom = playerView.bottomAnchor.constraint(equalTo: subtitleText.bottomAnchor, constant: 60)
        let fill = { (view: NSView) -> [NSLayoutConstraint] in
            [view.leadingAnchor.constraint(equalTo: self.leadingAnchor), view.trailingAnchor.constraint(equalTo: self.trailingAnchor),
             view.topAnchor.constraint(equalTo: self.topAnchor), view.bottomAnchor.constraint(equalTo: self.bottomAnchor)]
        }
        NSLayoutConstraint.activate(frameInsets + fill(canvas) + fill(dimView) + [
            glowView.leadingAnchor.constraint(equalTo: frameView.leadingAnchor, constant: -150),
            glowView.trailingAnchor.constraint(equalTo: frameView.trailingAnchor, constant: 150),
            glowView.topAnchor.constraint(equalTo: frameView.topAnchor, constant: -130),
            glowView.bottomAnchor.constraint(equalTo: frameView.bottomAnchor, constant: 110),

            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 34),
            titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: 34),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -350),
            subtitleLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 6),
            subtitleLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -350),

            playerView.leadingAnchor.constraint(equalTo: frameView.leadingAnchor, constant: 10),
            playerView.trailingAnchor.constraint(equalTo: frameView.trailingAnchor, constant: -10),
            playerView.topAnchor.constraint(equalTo: frameView.topAnchor, constant: 10),
            playerView.bottomAnchor.constraint(equalTo: frameView.bottomAnchor, constant: -10),

            subtitleText.centerXAnchor.constraint(equalTo: playerView.centerXAnchor),
            subtitleText.widthAnchor.constraint(lessThanOrEqualTo: playerView.widthAnchor, multiplier: 0.82),
            subtitleBottom,

            startStack.centerXAnchor.constraint(equalTo: frameView.centerXAnchor),
            startStack.centerYAnchor.constraint(equalTo: frameView.centerYAnchor),
            startStack.widthAnchor.constraint(lessThanOrEqualTo: frameView.widthAnchor, constant: -48),
            messageHint.widthAnchor.constraint(lessThanOrEqualToConstant: 460),

            nextUp.trailingAnchor.constraint(equalTo: playerView.trailingAnchor, constant: -24),
            nextUp.bottomAnchor.constraint(equalTo: playerView.bottomAnchor, constant: -84),

            openButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -34),
            openButton.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -22),
            statusLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 34),
            statusLabel.centerYAnchor.constraint(equalTo: openButton.centerYAnchor),
            statusLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -320),
        ])

        clockObserver = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.1, preferredTimescale: 600), queue: .main) { [weak self] time in
            self?.tick(time.seconds)
        }
        playingObservation = player.observe(\.timeControlStatus, options: [.new]) { [weak self] _, _ in
            DispatchQueue.main.async { self?.playingChanged() }
        }
        ambient.onColour = { [weak self] colour in
            if ProcessInfo.processInfo.environment["COZY_DEBUG"] != nil { FileHandle.standardError.write("glow \(colour)\n".data(using: .utf8)!) }
            self?.glowView.setColour(colour, animated: true)
        }

        showStart()
        applyColours()
    }

    override func layout() {
        super.layout()
        let height = playerView.bounds.height
        subtitleBottom.constant = max(36, height * 0.1)
        renderSubtitle(currentCueText)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeInKeyWindow, .inVisibleRect], owner: self, userInfo: nil))
        showStart()
    }

    // MARK: Light and colour

    private func applyColours() {
        let evening = isEvening
        canvas.evening = evening
        let palette = Palette.current(evening: evening)
        // Over a dimmed room the words need the evening's light ink to stay readable.
        let ink = roomDimmed ? Palette.current(evening: true) : palette
        titleLabel.textColor = ink.ink
        subtitleLabel.textColor = ink.softInk
        statusLabel.textColor = ink.softInk
        frameView.layer?.backgroundColor = (isFullScreen ? NSColor.black : palette.frame).cgColor
        frameView.layer?.borderColor = (dropHighlighted ? Palette.rgb(0xFFC56B) : palette.frameEdge).cgColor
        frameView.layer?.borderWidth = isFullScreen ? 0 : (dropHighlighted ? 3 : 1)
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyColours()
    }

    /// Lights down while a video plays, up when it stops; the wall takes the picture's colour.
    private func playingChanged() {
        let dim = roomDimmed
        let glow = dim && Prefs.flag(Prefs.roomLight)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = dim ? 1.4 : 0.6
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.16, 1, 0.3, 1)
            dimView.animator().alphaValue = dim ? (isEvening ? 0.55 : 0.62) : 0
            glowView.animator().alphaValue = glow ? 1 : 0
        }
        if glow { ambient.start() } else { ambient.stop() }
        applyColours()
        if isPlaying { scheduleChromeHide() } else { showChrome() }
    }

    /// Settings changed in the menus.
    func preferencesChanged() {
        playingChanged()
        renderSubtitle(currentCueText)
    }

    // MARK: Words around the screen fade while you watch

    private var chromeViews: [NSView] { [titleLabel, subtitleLabel, statusLabel, openButton] }

    override func mouseMoved(with event: NSEvent) {
        super.mouseMoved(with: event)
        showChrome()
        if isPlaying { scheduleChromeHide() }
    }

    private func showChrome() {
        idleTimer?.invalidate()
        guard !chromeShown else { return }
        chromeShown = true
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.25
            chromeViews.forEach { $0.animator().alphaValue = 1 }
        }
    }

    private func scheduleChromeHide() {
        idleTimer?.invalidate()
        idleTimer = Timer.scheduledTimer(withTimeInterval: 2.5, repeats: false) { [weak self] _ in
            guard let self, self.isPlaying, self.hasVideo else { return }
            self.chromeShown = false
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.8
                self.chromeViews.forEach { $0.animator().alphaValue = 0 }
            }
            NSCursor.setHiddenUntilMouseMoves(true)
        }
    }

    // MARK: Full screen

    func setFullScreen(_ on: Bool) {
        isFullScreen = on
        let inset: CGFloat = on ? 0 : 1
        frameInsets[0].constant = 34 * inset
        frameInsets[1].constant = 34 * inset
        frameInsets[2].constant = on ? 0 : 156
        frameInsets[3].constant = on ? 0 : 78
        frameView.layer?.cornerRadius = on ? 0 : 20
        playerView.layer?.cornerRadius = on ? 0 : 12
        chromeViews.forEach { $0.isHidden = on || ($0 === openButton && !hasVideo) }
        applyColours()
        playingChanged()
    }

    // MARK: The start screen

    /// Continue watching when there is something to carry on with; otherwise one line and one button.
    func showStart(message: (String, String)? = nil) {
        statusObservation = nil
        ambient.detach()
        player.replaceCurrentItem(with: nil)
        currentURL = nil
        cues = []
        subtitleFile = nil
        renderSubtitle(nil)
        nextUp.hide()
        playerView.isHidden = true
        openButton.isHidden = true
        startStack.isHidden = false
        titleLabel.stringValue = "Cozy Video Player"
        window?.title = "Cozy Video Player"

        let shelfWidth = max(240, bounds.width - 68 - 48)
        let cards = message == nil ? shelf.reload(from: resume, fitting: shelfWidth) : 0
        shelf.isHidden = cards == 0
        if let (title, hint) = message {
            messageTitle.stringValue = title
            messageHint.stringValue = hint
            messageTitle.isHidden = false
            chooseButton.title = "Choose another video…"
        } else if cards > 0 {
            messageTitle.isHidden = true
            messageHint.stringValue = "Or drop a video anywhere in this window."
            chooseButton.title = "Open a video…"
        } else {
            messageTitle.isHidden = false
            messageTitle.stringValue = "Drop a video here"
            messageHint.stringValue = "MP4, MOV and M4V work best. Subtitle files next to the video are picked up by themselves."
            chooseButton.title = "Choose a video…"
        }
        subtitleLabel.stringValue = cards > 0 ? "Pick up where you left off." : "A quiet room for watching a video from your Mac."
        say(cards > 0 ? "Nothing leaves this Mac." : "Nothing leaves this Mac: the player only opens files you choose.")
        dimView.alphaValue = 0
        glowView.alphaValue = 0
        showChrome()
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
        nextUp.hide()
        currentURL = url
        recent.note(url)

        let item = AVPlayerItem(url: url)
        ambient.attach(to: item)
        statusObservation = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            DispatchQueue.main.async { self?.itemStatusChanged(item) }
        }
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = NotificationCenter.default.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main) { [weak self] _ in
            self?.videoFinished()
        }
        player.replaceCurrentItem(with: item)

        cues = []
        subtitleFile = nil
        renderSubtitle(nil)
        if let sidecar = Subtitles.sidecars(for: url).first { useSubtitles(sidecar, announce: false) }

        startStack.isHidden = true
        playerView.isHidden = false
        openButton.isHidden = isFullScreen
        titleLabel.stringValue = url.deletingPathExtension().lastPathComponent
        subtitleLabel.stringValue = "Space pauses. The arrow keys skip 10 seconds and change the volume."
        window?.title = url.lastPathComponent
        say("Opening \(url.lastPathComponent)…")
    }

    private func itemStatusChanged(_ item: AVPlayerItem) {
        guard item === player.currentItem, let url = currentURL else { return }
        switch item.status {
        case .readyToPlay:
            var note = ""
            if let position = resume.position(for: url) {
                player.seek(to: CMTime(seconds: position, preferredTimescale: 600))
                note = "Carried on from \(formatTime(position)), where you stopped last time."
            } else {
                note = "Playing \(url.lastPathComponent)."
            }
            if let subtitleFile { note += " Subtitles from \(subtitleFile.lastPathComponent)." }
            say(note)
            player.rate = speed
        case .failed:
            let needsDecoder = VideoKind.mayWork.contains(url.pathExtension.lowercased())
            let name = url.lastPathComponent
            showStart(message: ("This video could not be played",
                                needsDecoder
                                    ? "macOS cannot read what is inside this \(url.pathExtension.uppercased()) file. MP4, MOV and M4V files work best."
                                    : "The file may be damaged or unfinished. Try another video."))
            say("Could not play \(name).")
        default:
            break
        }
    }

    private func videoFinished() {
        guard let url = currentURL else { return }
        resume.forget(url)
        Thumbnails.forget(path: url.path)
        if let next = Series.next(after: url) {
            nextUp.show(next: next, seconds: Prefs.flag(Prefs.autoNext) ? 8 : 0)
            say("Finished \(url.deletingPathExtension().lastPathComponent).")
        } else {
            say("Finished. Press Space to watch it again, or open another video.")
        }
        showChrome()
    }

    private func playNextEpisode() {
        guard let url = currentURL, let next = Series.next(after: url) else { return }
        loadVideo(next)
    }

    @objc func playNextInFolder() {
        guard let url = currentURL else { return }
        if let next = Series.next(after: url) { loadVideo(next) } else { say("This is the last video in its folder.") }
    }

    var hasNextInFolder: Bool { currentURL.flatMap(Series.next(after:)) != nil }

    /// Saves where the current video is, so it can carry on from there next time.
    func rememberPosition() {
        guard let url = currentURL, let item = player.currentItem, item.status == .readyToPlay else { return }
        resume.save(position: player.currentTime().seconds, duration: item.duration.seconds, for: url)
    }

    /// Back to Continue watching.
    @objc func closeVideo() {
        guard hasVideo else { return }
        player.pause()
        rememberPosition()
        showStart()
    }

    private func say(_ message: String) {
        statusLabel.stringValue = message
    }

    // MARK: Subtitles

    private var currentCueText: String?

    private func tick(_ seconds: Double) {
        guard !cues.isEmpty else { return }
        let text = Subtitles.cue(at: seconds, in: cues)?.text
        if text != currentCueText { renderSubtitle(text) }
    }

    private func renderSubtitle(_ text: String?) {
        currentCueText = text
        guard let text, !text.isEmpty, hasVideo else {
            subtitleText.isHidden = true
            return
        }
        let scale = CGFloat(UserDefaults.standard.double(forKey: Prefs.subtitleScale))
        let size = max(15, min(44, playerView.bounds.height * 0.048)) * (scale > 0 ? scale : 1)
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.95)
        shadow.shadowBlurRadius = 4
        shadow.shadowOffset = NSSize(width: 0, height: -1)
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        subtitleText.attributedStringValue = NSAttributedString(string: text, attributes: [
            .font: NSFont.systemFont(ofSize: size, weight: .semibold),
            .foregroundColor: NSColor.white,
            .shadow: shadow,
            .paragraphStyle: style,
        ])
        subtitleText.isHidden = false
    }

    private func useSubtitles(_ file: URL, announce: Bool) {
        guard let loaded = Subtitles.load(file) else {
            say("“\(file.lastPathComponent)” has no subtitles this player can read.")
            return
        }
        cues = loaded
        subtitleFile = file
        renderSubtitle(Subtitles.cue(at: player.currentTime().seconds, in: cues)?.text)
        if announce { say("Subtitles from \(file.lastPathComponent).") }
    }

    @objc func chooseSubtitleFile() {
        let panel = NSOpenPanel()
        panel.title = "Choose a subtitle file"
        panel.prompt = "Use"
        panel.allowedContentTypes = Subtitles.extensions.sorted().compactMap { UTType(filenameExtension: $0) }
        panel.directoryURL = currentURL?.deletingLastPathComponent()
        if panel.runModal() == .OK, let url = panel.url { useSubtitles(url, announce: true) }
    }

    @objc func subtitlesOff() {
        cues = []
        subtitleFile = nil
        renderSubtitle(nil)
        say("Subtitles off.")
    }

    func changeSubtitleSize(by step: Double) {
        let now = UserDefaults.standard.double(forKey: Prefs.subtitleScale)
        let next = min(1.8, max(0.6, (now > 0 ? now : 1) + step))
        UserDefaults.standard.set(next, forKey: Prefs.subtitleScale)
        renderSubtitle(currentCueText)
        say("Subtitle size \(Int((next * 100).rounded()))%.")
    }

    // MARK: Playback commands (used by the Playback menu and its keys)

    @objc func togglePlay() {
        guard let item = player.currentItem else { return }
        nextUp.hide()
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

    // MARK: Drag and drop (a subtitle file can be dropped on a playing video too)

    private func droppedFile(_ pasteboard: NSPasteboard) -> URL? {
        let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]
        return urls?.first { VideoKind.isVideo($0) || (hasVideo && Subtitles.extensions.contains($0.pathExtension.lowercased())) }
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        let accepted = droppedFile(sender.draggingPasteboard) != nil
        dropHighlighted = accepted
        return accepted ? .copy : []
    }

    override func draggingExited(_ sender: NSDraggingInfo?) { dropHighlighted = false }
    override func draggingEnded(_ sender: NSDraggingInfo) { dropHighlighted = false }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        dropHighlighted = false
        guard let url = droppedFile(sender.draggingPasteboard) else {
            say("That is not a video this player knows. Try an MP4, MOV or M4V file.")
            return false
        }
        if VideoKind.isVideo(url) { loadVideo(url) } else { useSubtitles(url, announce: true) }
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

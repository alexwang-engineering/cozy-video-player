import Cocoa
import AVKit
import AVFoundation
import UniformTypeIdentifiers

/// The whole window. Before a video: Tonight, the evening drawn as a line.
/// While a video is on: the picture, with its own light filling the window around it.
final class RootView: NSView {
    let player = AVPlayer()
    private let sky = SkyView()
    private let tonight = TonightView()
    private let field = LightField()
    private let playerView = AVPlayerView()
    private let subtitleText = NSTextField(wrappingLabelWithString: "")
    private let nextUp = NextUpPanel()
    private let titleLabel = NSTextField(labelWithString: "")
    private let infoLabel = NSTextField(labelWithString: "")
    private let dropRing = NSView()

    private let resume = ResumeStore()
    private let recent = RecentFiles()
    private let ambient = AmbientSampler()
    private(set) var currentURL: URL?
    private var audioGroup: AVMediaSelectionGroup?
    private var subtitleGroup: AVMediaSelectionGroup?
    private(set) var speed: Float = 1.0
    private(set) var subtitleFile: URL?
    private var cues: [SubtitleCue] = []
    private var currentCueText: String?
    private var statusObservation: NSKeyValueObservation?
    private var playingObservation: NSKeyValueObservation?
    private var clockObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var idleTimer: Timer?
    private var noteTimer: Timer?
    private var chromeShown = true
    private var isFullScreen = false
    private var videoSize = CGSize(width: 16, height: 9)

    var hasVideo: Bool { currentURL != nil }
    private var isPlaying: Bool { player.timeControlStatus != .paused }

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
        appearance = NSAppearance(named: .darkAqua)
        registerForDraggedTypes([.fileURL])

        tonight.onOpen = { [weak self] path in self?.loadVideo(URL(fileURLWithPath: path)) }
        tonight.onRemove = { [weak self] path in
            guard let self else { return }
            self.resume.forget(URL(fileURLWithPath: path))
            Thumbnails.forget(path: path)
            self.showStart()
        }
        tonight.onChoose = { [weak self] in self?.openVideoPanel() }

        playerView.player = player
        playerView.controlsStyle = .floating
        playerView.videoGravity = .resizeAspect
        playerView.allowsPictureInPicturePlayback = true
        playerView.wantsLayer = true
        playerView.layer?.backgroundColor = NSColor.clear.cgColor
        playerView.layer?.shadowColor = NSColor.black.cgColor
        playerView.layer?.shadowOpacity = 0.35
        playerView.layer?.shadowRadius = 40

        subtitleText.alignment = .center
        subtitleText.maximumNumberOfLines = 3
        subtitleText.isHidden = true

        titleLabel.font = Typeface.text(15, .semibold)
        titleLabel.textColor = Palette.rgb(0xFFFFFF, 0.82)
        titleLabel.alignment = .center
        titleLabel.lineBreakMode = .byTruncatingMiddle
        infoLabel.font = Typeface.figures(13)
        infoLabel.textColor = Palette.rgb(0xFFFFFF, 0.62)
        infoLabel.alignment = .center
        infoLabel.lineBreakMode = .byTruncatingTail
        infoLabel.setAccessibilityLabel("Status")

        dropRing.wantsLayer = true
        dropRing.layer?.borderColor = Palette.now.cgColor
        dropRing.layer?.borderWidth = 3
        dropRing.layer?.cornerRadius = 10
        dropRing.isHidden = true

        nextUp.onPlay = { [weak self] in self?.playNextEpisode() }
        nextUp.onCancel = { [weak self] in self?.note("Finished. Press Space to watch it again.") }

        for view in [sky, tonight, field, playerView, subtitleText, titleLabel, infoLabel, nextUp, dropRing] as [NSView] {
            addSubview(view)
        }

        clockObserver = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.1, preferredTimescale: 600), queue: .main) { [weak self] time in
            self?.tick(time.seconds)
        }
        playingObservation = player.observe(\.timeControlStatus, options: [.new]) { [weak self] _, _ in
            DispatchQueue.main.async { self?.playingChanged() }
        }
        ambient.onFrame = { [weak self] image in self?.field.show(image, animated: true) }

        showStart()
    }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    override func layout() {
        super.layout()
        sky.frame = bounds
        tonight.frame = bounds
        field.frame = bounds
        dropRing.frame = bounds.insetBy(dx: 6, dy: 6)

        // The picture keeps its own shape and sits in the middle; the light fills the rest.
        let top: CGFloat = isFullScreen ? 0 : 64
        let bottom: CGFloat = isFullScreen ? 0 : 40
        let sides: CGFloat = isFullScreen ? 0 : 40
        let room = NSRect(x: sides, y: top, width: bounds.width - 2 * sides, height: bounds.height - top - bottom)
        playerView.frame = AVMakeRect(aspectRatio: videoSize, insideRect: room).integral

        titleLabel.frame = NSRect(x: 90, y: 12, width: bounds.width - 180, height: 20)
        infoLabel.frame = NSRect(x: 90, y: 34, width: bounds.width - 180, height: 18)

        nextUp.layoutSubtreeIfNeeded()
        let panel = nextUp.fittingSize
        // Top right of the picture: at the end of a video the system playback bar takes the bottom.
        nextUp.frame = NSRect(x: playerView.frame.maxX - panel.width - 24, y: playerView.frame.minY + 24,
                              width: panel.width, height: panel.height)
        renderSubtitle(currentCueText)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeInKeyWindow, .inVisibleRect], owner: self, userInfo: nil))
        if !hasVideo { showStart() }
        // Start with nothing selected, so no row carries a focus ring until the keyboard is used (Tab).
        window?.initialFirstResponder = self
        window?.makeFirstResponder(self)
    }

    // MARK: Light

    /// Playing: the light of the picture fills the window. Paused or finished: it stays, dimmed, and the words come back.
    private func playingChanged() {
        guard hasVideo else { return }
        let lit = Prefs.flag(Prefs.roomLight)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = isPlaying ? 1.2 : 0.5
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.16, 1, 0.3, 1)
            field.animator().alphaValue = lit ? (isPlaying ? 1 : 0.55) : 0
        }
        if isPlaying && lit { ambient.start() } else { ambient.stop() }
        updateInfo()
        if isPlaying { scheduleChromeHide() } else { showChrome() }
    }

    /// Settings changed in the menus.
    func preferencesChanged() {
        playingChanged()
        renderSubtitle(currentCueText)
    }

    // MARK: Words around the picture fade while you watch

    private var chromeViews: [NSView] { [titleLabel, infoLabel] }

    override func mouseMoved(with event: NSEvent) {
        super.mouseMoved(with: event)
        guard hasVideo else { return }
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

    /// "7 min left · ends 21:46", or a short note that replaces it for a few seconds.
    private func updateInfo() {
        guard noteTimer == nil, let item = player.currentItem, item.status == .readyToPlay else { return }
        let position = player.currentTime().seconds
        let duration = item.duration.seconds
        var text = timeLeftLabel(position: position, duration: duration)
        if duration.isFinite {
            let rate = Double(max(speed, 0.1))
            text += " · ends \(Tonight.clock(Date().addingTimeInterval(max(0, duration - position) / rate)))"
        }
        if !isPlaying { text = "Paused · " + text }
        infoLabel.stringValue = text
    }

    private func note(_ message: String) {
        infoLabel.stringValue = message
        noteTimer?.invalidate()
        noteTimer = Timer.scheduledTimer(withTimeInterval: 4, repeats: false) { [weak self] _ in
            self?.noteTimer = nil
            self?.updateInfo()
        }
        showChrome()
        if isPlaying { scheduleChromeHide() }
    }

    // MARK: Full screen

    func setFullScreen(_ on: Bool) {
        isFullScreen = on
        chromeViews.forEach { $0.isHidden = on }
        needsLayout = true
    }

    // MARK: The start screen

    /// Tonight: the unfinished videos as bars on a clock, or a message when something went wrong.
    func showStart(message: (String, String)? = nil) {
        statusObservation = nil
        ambient.detach()
        player.replaceCurrentItem(with: nil)
        currentURL = nil
        cues = []
        subtitleFile = nil
        renderSubtitle(nil)
        nextUp.hide()
        noteTimer?.invalidate()
        noteTimer = nil
        idleTimer?.invalidate()
        window?.title = "Tonight"

        tonight.reload(entries: message == nil ? resume.entries() : [], message: message)
        tonight.isHidden = false
        sky.isHidden = false
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.35
            field.animator().alphaValue = 0
            tonight.animator().alphaValue = 1
            sky.animator().alphaValue = 1
        }, completionHandler: { [weak self] in
            guard let self, !self.hasVideo else { return }
            self.field.isHidden = true
        })
        playerView.isHidden = true
        chromeViews.forEach { $0.isHidden = true }
        field.show(nil, animated: false)
        chromeShown = true
        chromeViews.forEach { $0.alphaValue = 1 }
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
            if hasVideo { note("This player only opens files that are on your Mac.") }
            return
        }
        guard VideoKind.isVideo(url) else {
            if hasVideo { note("That is not a video this player knows.") } else {
                showStart(message: ("That is not a video", "“\(url.lastPathComponent)” is not a file this player knows. Try an MP4, MOV or M4V file."))
            }
            return
        }
        guard FileManager.default.isReadableFile(atPath: url.path) else {
            showStart(message: ("This video could not be found", "“\(url.lastPathComponent)” may have been moved or deleted."))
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
        audioGroup = nil
        subtitleGroup = nil
        Task { @MainActor [weak self] in
            let group = try? await item.asset.loadMediaSelectionGroup(for: .audible)
            let subtitles = try? await item.asset.loadMediaSelectionGroup(for: .legible)
            guard let self, self.player.currentItem === item else { return }
            self.audioGroup = group
            self.subtitleGroup = subtitles
        }

        cues = []
        subtitleFile = nil
        renderSubtitle(nil)
        if let sidecar = Subtitles.sidecars(for: url).first { useSubtitles(sidecar, announce: false) }

        // Light the window with the frame where this video stopped, before the first new frame arrives.
        let start = resume.position(for: url) ?? 0
        Thumbnails.load(path: url.path, position: start) { [weak self] image in
            guard let self, self.currentURL == url, let image, let soft = AmbientSampler.field(from: image) else { return }
            self.field.show(soft, animated: true)
        }

        titleLabel.stringValue = url.deletingPathExtension().lastPathComponent
        infoLabel.stringValue = "Opening…"
        window?.title = url.lastPathComponent
        chromeViews.forEach { $0.isHidden = isFullScreen; $0.alphaValue = 1 }
        playerView.isHidden = false
        playerView.alphaValue = 0
        field.isHidden = false
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.35
            tonight.animator().alphaValue = 0
            sky.animator().alphaValue = 0
            field.animator().alphaValue = Prefs.flag(Prefs.roomLight) ? 0.55 : 0
            playerView.animator().alphaValue = 1
        }, completionHandler: { [weak self] in
            guard let self, self.hasVideo else { return }
            self.tonight.isHidden = true
            self.sky.isHidden = true
        })
    }

    private func itemStatusChanged(_ item: AVPlayerItem) {
        guard item === player.currentItem, let url = currentURL else { return }
        switch item.status {
        case .readyToPlay:
            let size = item.presentationSize
            if size.width > 0, size.height > 0 { videoSize = size; needsLayout = true }
            var message = ""
            if let position = resume.position(for: url) {
                // Exact, so a file with few key frames does not jump far past where you stopped.
                player.seek(to: CMTime(seconds: position, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
                message = "Carried on from \(formatTime(position))"
            }
            if let subtitleFile { message += (message.isEmpty ? "" : " · ") + "subtitles from \(subtitleFile.lastPathComponent)" }
            player.rate = speed
            if message.isEmpty { updateInfo() } else { note(message) }
        case .failed:
            let needsDecoder = VideoKind.mayWork.contains(url.pathExtension.lowercased())
            showStart(message: ("This video could not be played",
                                needsDecoder
                                    ? "macOS cannot read what is inside this \(url.pathExtension.uppercased()) file. MP4, MOV and M4V files work best."
                                    : "The file may be damaged or unfinished. Try another video."))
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
            needsLayout = true
            note("Finished \(url.deletingPathExtension().lastPathComponent)")
        } else {
            note("Finished. Press Space to watch it again, or ⌘⌫ to go back to Tonight.")
        }
    }

    private func playNextEpisode() {
        guard let url = currentURL, let next = Series.next(after: url) else { return }
        loadVideo(next)
    }

    @objc func playNextInFolder() {
        guard let url = currentURL else { return }
        if let next = Series.next(after: url) { loadVideo(next) } else { note("This is the last video in its folder.") }
    }

    var hasNextInFolder: Bool { currentURL.flatMap(Series.next(after:)) != nil }

    /// Saves where the current video is, so it can carry on from there next time.
    func rememberPosition() {
        guard let url = currentURL, let item = player.currentItem, item.status == .readyToPlay else { return }
        resume.save(position: player.currentTime().seconds, duration: item.duration.seconds, for: url)
    }

    /// Back to Tonight.
    @objc func closeVideo() {
        guard hasVideo else { return }
        player.pause()
        rememberPosition()
        showStart()
    }

    // MARK: Subtitles

    private func tick(_ seconds: Double) {
        if !cues.isEmpty {
            let text = Subtitles.cue(at: seconds, in: cues)?.text
            if text != currentCueText { renderSubtitle(text) }
        }
        if Int(seconds * 10) % 10 == 0 { updateInfo() }
    }

    private func renderSubtitle(_ text: String?) {
        currentCueText = text
        guard let text, !text.isEmpty, hasVideo else {
            subtitleText.isHidden = true
            return
        }
        let scale = CGFloat(UserDefaults.standard.double(forKey: Prefs.subtitleScale))
        let size = max(17, min(46, playerView.frame.height * 0.056)) * (scale > 0 ? scale : 1)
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
        let width = playerView.frame.width * 0.82
        let fit = subtitleText.sizeThatFits(NSSize(width: width, height: 400))
        let bottomGap = max(36, playerView.frame.height * 0.1)
        subtitleText.frame = NSRect(x: playerView.frame.midX - width / 2, y: playerView.frame.maxY - bottomGap - fit.height,
                                    width: width, height: fit.height)
        subtitleText.isHidden = false
    }

    private func useSubtitles(_ file: URL, announce: Bool) {
        guard let loaded = Subtitles.load(file) else {
            note("“\(file.lastPathComponent)” has no subtitles this player can read.")
            return
        }
        cues = loaded
        subtitleFile = file
        renderSubtitle(Subtitles.cue(at: player.currentTime().seconds, in: cues)?.text)
        if announce { note("Subtitles from \(file.lastPathComponent)") }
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
        note("Subtitles off")
    }

    func changeSubtitleSize(by step: Double) {
        let now = UserDefaults.standard.double(forKey: Prefs.subtitleScale)
        let next = min(1.8, max(0.6, (now > 0 ? now : 1) + step))
        UserDefaults.standard.set(next, forKey: Prefs.subtitleScale)
        renderSubtitle(currentCueText)
        note("Subtitle size \(Int((next * 100).rounded()))%")
    }

    // MARK: Playback commands (used by the Playback menu and its keys)

    @objc func togglePlay() {
        guard let item = player.currentItem else { return }
        nextUp.hide()
        if player.rate == 0 {
            let duration = item.duration.seconds
            if duration.isFinite, player.currentTime().seconds >= duration - 0.5 { player.seek(to: .zero) }
            player.rate = speed
        } else {
            player.pause()
            rememberPosition()
        }
    }

    func skip(by seconds: Double) {
        guard let item = player.currentItem else { return }
        let target = Playback.skipTarget(from: player.currentTime().seconds, by: seconds, duration: item.duration.seconds)
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        note("\(seconds < 0 ? "Back" : "Forward") to \(formatTime(target))")
    }

    @objc func skipBack() { skip(by: -Playback.skipSeconds) }
    @objc func skipForward() { skip(by: Playback.skipSeconds) }

    func changeVolume(up: Bool) {
        player.isMuted = false
        player.volume = Playback.steppedVolume(player.volume, up: up)
        note("Volume \(Int((player.volume * 100).rounded()))%")
    }

    @objc func volumeUp() { changeVolume(up: true) }
    @objc func volumeDown() { changeVolume(up: false) }

    func setSpeed(_ newSpeed: Float) {
        speed = newSpeed
        if player.rate != 0 { player.rate = newSpeed }
        note("Speed \(Playback.speedLabel(newSpeed))")
    }

    // MARK: Drag and drop (a subtitle file can be dropped on a playing video too)

    private func droppedFile(_ pasteboard: NSPasteboard) -> URL? {
        let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]
        return urls?.first { VideoKind.isVideo($0) || (hasVideo && Subtitles.extensions.contains($0.pathExtension.lowercased())) }
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        let accepted = droppedFile(sender.draggingPasteboard) != nil
        dropRing.isHidden = !accepted
        return accepted ? .copy : []
    }

    override func draggingExited(_ sender: NSDraggingInfo?) { dropRing.isHidden = true }
    override func draggingEnded(_ sender: NSDraggingInfo) { dropRing.isHidden = true }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        dropRing.isHidden = true
        guard let url = droppedFile(sender.draggingPasteboard) else { return false }
        if VideoKind.isVideo(url) { loadVideo(url) } else { useSubtitles(url, announce: true) }
        return true
    }

    // MARK: Audio tracks (a film with a dubbed and an original soundtrack, say)

    /// The soundtracks to choose from, with the one playing marked; empty when there is only one.
    var audioChoices: [(name: String, playing: Bool)] {
        guard let group = audioGroup, group.options.count > 1, let item = player.currentItem else { return [] }
        let playing = item.currentMediaSelection.selectedMediaOption(in: group)
        return group.options.enumerated().map { i, option in (Self.trackName(option, number: i + 1), option == playing) }
    }

    func chooseAudio(_ index: Int) {
        guard let group = audioGroup, group.options.indices.contains(index), let item = player.currentItem else { return }
        item.select(group.options[index], in: group)
        note("Audio: \(Self.trackName(group.options[index], number: index + 1))")
    }

    private static func trackName(_ option: AVMediaSelectionOption, number: Int) -> String {
        let name = option.displayName(with: .current)
        return name.isEmpty ? "Track \(number)" : name
    }

    // MARK: Subtitles inside the video file

    /// AVFoundation also lists a "Forced" copy of each language (only signs and foreign speech): not a choice here.
    private var subtitleOptions: [AVMediaSelectionOption] {
        guard let group = subtitleGroup else { return [] }
        return AVMediaSelectionGroup.mediaSelectionOptions(from: group.options, withoutMediaCharacteristics: [.containsOnlyForcedSubtitles])
    }

    /// The subtitle tracks stored in the video itself, with the one showing marked.
    var embeddedSubtitleChoices: [(name: String, showing: Bool)] {
        guard let group = subtitleGroup, let item = player.currentItem else { return [] }
        let showing = item.currentMediaSelection.selectedMediaOption(in: group)
        let fromVideo = subtitleFile == currentURL
        return subtitleOptions.enumerated().map { i, option in (Self.trackName(option, number: i + 1), fromVideo && option == showing) }
    }

    /// Shows one of them in this player's own subtitle style (so Bigger and Smaller work too).
    func chooseEmbeddedSubtitles(_ index: Int) {
        let options = subtitleOptions
        guard let group = subtitleGroup, options.indices.contains(index), let item = player.currentItem else { return }
        cues = []
        subtitleFile = currentURL   // the subtitles come from the video itself
        renderSubtitle(nil)
        if !item.outputs.contains(where: { $0 is AVPlayerItemLegibleOutput }) {
            let output = AVPlayerItemLegibleOutput()
            output.suppressesPlayerRendering = true
            output.setDelegate(self, queue: .main)
            item.add(output)
        }
        item.select(options[index], in: group)
        note("Subtitles: \(Self.trackName(options[index], number: index + 1))")
    }

    private func embeddedSubtitlesOff() {
        guard let group = subtitleGroup, let item = player.currentItem,
              item.currentMediaSelection.selectedMediaOption(in: group) != nil else { return }
        item.select(nil, in: group)
    }

    // MARK: Picture of the window (for the README and CI)

    /// Draws this view into a PNG without showing a window.
    func pngSnapshot() -> Data? {
        layoutSubtreeIfNeeded()
        guard let rep = bitmapImageRepForCachingDisplay(in: bounds) else { return nil }
        cacheDisplay(in: bounds, to: rep)
        return rep.representation(using: .png, properties: [:])
    }
}

extension RootView: AVPlayerItemLegibleOutputPushDelegate {
    nonisolated func legibleOutput(_ output: AVPlayerItemLegibleOutput, didOutputAttributedStrings strings: [NSAttributedString],
                                   nativeSampleBuffers: [Any], forItemTime itemTime: CMTime) {
        let text = strings.map(\.string).joined(separator: "\n")
        MainActor.assumeIsolated { self.showEmbeddedCue(text, from: output) }
    }

    private func showEmbeddedCue(_ text: String, from output: AVPlayerItemLegibleOutput) {
        guard let item = player.currentItem, item.outputs.contains(output), let group = subtitleGroup,
              item.currentMediaSelection.selectedMediaOption(in: group) != nil else { return }
        // a subtitle file chosen since, or Subtitles Off, replaces the video's own
        guard subtitleFile == currentURL, cues.isEmpty else { embeddedSubtitlesOff(); return }
        renderSubtitle(text.isEmpty ? nil : text)
    }
}

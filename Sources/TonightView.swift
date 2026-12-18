import AppKit
import AVFoundation

/// Still frames for the Tonight rows, saved in Application Support so they appear at once next time.
enum Thumbnails {
    static var folder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Tonight/Thumbnails", isDirectory: true)
    }

    static func file(for path: String, position: Double) -> URL {
        folder.appendingPathComponent("\(stableKey(path))-\(Int(position)).jpg")
    }

    static func load(path: String, position: Double, completion: @escaping (CGImage?) -> Void) {
        let cached = file(for: path, position: position)
        if let image = NSImage(contentsOf: cached)?.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            completion(image)
            return
        }
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: URL(fileURLWithPath: path)))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 480, height: 270)
        generator.requestedTimeToleranceBefore = CMTime(seconds: 2, preferredTimescale: 600)
        generator.requestedTimeToleranceAfter = CMTime(seconds: 2, preferredTimescale: 600)
        generator.generateCGImageAsynchronously(for: CMTime(seconds: position, preferredTimescale: 600)) { image, _, _ in
            guard let image else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            let data = NSBitmapImageRep(cgImage: image).representation(using: .jpeg, properties: [.compressionFactor: 0.82])
            forget(path: path)
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try? data?.write(to: cached)
            DispatchQueue.main.async { completion(image) }
        }
    }

    /// The saved frames that belong to none of `paths`: short clips, finished or
    /// pushed-out videos leave theirs behind otherwise, and the folder only grows.
    static func stale(names: [String], keeping paths: [String]) -> [String] {
        let kept = Set(paths.map { stableKey($0) + "-" })
        return names.filter { name in
            guard let dash = name.firstIndex(of: "-") else { return true }
            return !kept.contains(String(name[...dash]))
        }
    }

    static func prune(keeping paths: [String]) {
        let manager = FileManager.default
        for name in stale(names: (try? manager.contentsOfDirectory(atPath: folder.path)) ?? [], keeping: paths) {
            try? manager.removeItem(at: folder.appendingPathComponent(name))
        }
    }

    static func forget(path: String) {
        let prefix = stableKey(path) + "-"
        let manager = FileManager.default
        for name in (try? manager.contentsOfDirectory(atPath: folder.path)) ?? [] where name.hasPrefix(prefix) {
            try? manager.removeItem(at: folder.appendingPathComponent(name))
        }
    }
}

/// One unfinished video: its frame and name on the left, and a bar that starts at "now"
/// and is as long as the time it has left. The next video in its folder, if any, follows as a dashed bar.
final class TonightRow: NSView {
    static let height: CGFloat = 96
    let entry: ResumeStore.Entry
    var onOpen: ((String) -> Void)?
    var onRemove: ((String) -> Void)?
    /// Minutes of the next video in the folder, once its length is known.
    private(set) var nextMinutes: Double?
    private(set) var nextName: String?
    var isFirst = false { didSet { refreshStyle() } }

    private let picture = NSImageView()
    private let name = NSTextField(labelWithString: "")
    private let stopped = NSTextField(labelWithString: "")
    private let bar = NSView()
    private let nextBar = CAShapeLayer()
    private let label = NSTextField(labelWithString: "")
    private var hovering = false { didSet { needsDisplay = true } }
    private var axisX: CGFloat = 300
    private var scale: CGFloat = 14

    var minutesLeft: Double { max(0, entry.duration - entry.position) / 60 }
    var totalMinutes: Double { minutesLeft + (nextMinutes ?? 0) }

    init(entry: ResumeStore.Entry) {
        self.entry = entry
        super.init(frame: .zero)
        wantsLayer = true

        picture.imageScaling = .scaleProportionallyUpOrDown
        picture.wantsLayer = true
        picture.layer?.cornerRadius = 6
        picture.layer?.masksToBounds = true
        picture.layer?.backgroundColor = Palette.rgb(0xFFFFFF, 0.06).cgColor
        picture.layer?.contentsGravity = .resizeAspectFill
        name.stringValue = URL(fileURLWithPath: entry.path).deletingPathExtension().lastPathComponent
        name.font = Typeface.text(16, .semibold)
        name.textColor = Palette.ink
        name.lineBreakMode = .byTruncatingMiddle
        stopped.stringValue = "Stopped at \(formatTime(entry.position))"
        stopped.font = Typeface.figures(13)
        stopped.textColor = Palette.softInk
        bar.wantsLayer = true
        bar.layer?.cornerRadius = 17
        nextBar.fillColor = nil
        nextBar.strokeColor = Palette.rgb(0xE9EDF3, 0.38).cgColor
        nextBar.lineWidth = 1.5
        nextBar.lineDashPattern = [5, 4]
        label.font = Typeface.figures(14, .semibold)
        label.lineBreakMode = .byClipping
        for view in [picture, name, stopped, bar, label] as [NSView] { addSubview(view) }
        layer?.addSublayer(nextBar)

        let remove = NSMenuItem(title: "Remove from Tonight", action: #selector(removeSelf), keyEquivalent: "")
        remove.target = self
        menu = NSMenu()
        menu?.addItem(remove)

        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityCustomActions([NSAccessibilityCustomAction(name: "Remove from Tonight") { [weak self] in
            self?.removeSelf(); return true
        }])
        refreshStyle()

        Thumbnails.load(path: entry.path, position: entry.position) { [weak self] image in
            guard let self, let image else { return }
            self.picture.image = NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))
        }
        if let next = Series.next(after: URL(fileURLWithPath: entry.path)) {
            Task { [weak self] in
                guard let duration = try? await AVURLAsset(url: next).load(.duration), duration.seconds.isFinite else { return }
                await MainActor.run {
                    guard let self else { return }
                    self.nextMinutes = duration.seconds / 60
                    self.nextName = next.deletingPathExtension().lastPathComponent
                    (self.superview as? TonightView)?.needsLayout = true
                    self.needsLayout = true
                }
            }
        }
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override var focusRingMaskBounds: NSRect { bounds }
    override func drawFocusRingMask() { NSBezierPath(roundedRect: bounds.insetBy(dx: -8, dy: 2), xRadius: 10, yRadius: 10).fill() }

    private func refreshStyle() {
        bar.layer?.backgroundColor = (isFirst ? Palette.ink : Palette.barFill).cgColor
        picture.layer?.borderWidth = isFirst ? 2 : 0
        picture.layer?.borderColor = Palette.ink.cgColor
    }

    /// `axisX` is where "now" is, in this row's own coordinates; `scale` is points per minute.
    func place(axisX: CGFloat, scale: CGFloat, now: Date) {
        self.axisX = axisX
        self.scale = scale
        let left = minutesLeft
        let ends = Tonight.clock(now.addingTimeInterval(left * 60))
        let text = NSMutableAttributedString(string: timeLeftLabel(position: entry.position, duration: entry.duration),
                                             attributes: [.font: Typeface.figures(14, .semibold), .foregroundColor: Palette.ink])
        var rest = " · ends \(ends)"
        if let nextMinutes {
            rest += ", next in folder by \(Tonight.clock(now.addingTimeInterval((left + nextMinutes) * 60)))"
        }
        text.append(NSAttributedString(string: rest, attributes: [.font: Typeface.figures(14), .foregroundColor: Palette.softInk]))
        label.attributedStringValue = text
        setAccessibilityLabel("Carry on with \(name.stringValue). \(text.string).")
        needsLayout = true
    }

    override func layout() {
        super.layout()
        picture.frame = NSRect(x: 0, y: (bounds.height - 72) / 2, width: 128, height: 72)
        name.frame = NSRect(x: 144, y: bounds.height / 2 - 22, width: axisX - 156, height: 21)
        stopped.frame = NSRect(x: 144, y: bounds.height / 2 + 2, width: axisX - 156, height: 18)
        let width = max(6, CGFloat(minutesLeft) * scale)
        bar.frame = NSRect(x: axisX, y: (bounds.height - 34) / 2, width: width, height: 34)
        var labelX = bar.frame.maxX + 12
        if let nextMinutes {
            let rect = NSRect(x: bar.frame.maxX + 4, y: bar.frame.minY + 0.75, width: max(6, CGFloat(nextMinutes) * scale), height: 32.5)
            nextBar.path = CGPath(roundedRect: rect, cornerWidth: 16, cornerHeight: 16, transform: nil)
            labelX = rect.maxX + 12
        } else {
            nextBar.path = nil
        }
        label.sizeToFit()
        label.frame = NSRect(x: labelX, y: (bounds.height - label.frame.height) / 2,
                             width: max(0, min(label.frame.width, bounds.width - labelX)), height: label.frame.height)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard hovering else { return }
        Palette.rgb(0xFFFFFF, 0.05).setFill()
        NSBezierPath(roundedRect: bounds.insetBy(dx: -8, dy: 2), xRadius: 10, yRadius: 10).fill()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self))
    }

    override func mouseEntered(with event: NSEvent) { hovering = true; NSCursor.pointingHand.set() }
    override func mouseExited(with event: NSEvent) { hovering = false; NSCursor.arrow.set() }
    override func mouseUp(with event: NSEvent) {
        if bounds.contains(convert(event.locationInWindow, from: nil)) { onOpen?(entry.path) }
    }
    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 36, 49: onOpen?(entry.path)     // Return, Space
        case 51, 117: removeSelf()           // Delete, Forward Delete
        case 125, 126: focusNeighbour(below: event.keyCode == 125)   // Down, Up
        default: super.keyDown(with: event)
        }
    }

    /// Down and Up move between the rows, as in a list.
    private func focusNeighbour(below: Bool) {
        let rows = superview?.subviews.compactMap { $0 as? TonightRow } ?? []
        guard let index = rows.firstIndex(of: self) else { return }
        let next = index + (below ? 1 : -1)
        if rows.indices.contains(next) { window?.makeFirstResponder(rows[next]) }
    }
    override func accessibilityPerformPress() -> Bool { onOpen?(entry.path); return true }
    @objc private func removeSelf() { onRemove?(entry.path) }
}

/// The start screen: this evening drawn as a line. Every unfinished video is a bar starting now,
/// as long as the time it has left, so you can see what fits before bed.
final class TonightView: NSView {
    var onOpen: ((String) -> Void)?
    var onRemove: ((String) -> Void)?
    var onChoose: (() -> Void)?

    private let heading = NSTextField(labelWithString: "Tonight")
    private let clock = NSTextField(labelWithString: "")
    private let footnote = NSTextField(labelWithString: "Bars are as long as the time each video has left.")
    private let openButton = NSButton(title: "Open a video…", target: nil, action: nil)
    private let emptyTitle = NSTextField(labelWithString: "")
    private let emptyHint = NSTextField(wrappingLabelWithString: "")
    private let emptyButton = NSButton(title: "Choose a video…", target: nil, action: nil)
    private var rows: [TonightRow] = []
    private var entries: [ResumeStore.Entry] = []
    private var timer: Timer?
    private var message: (String, String)?
    var now = Date()

    private let side: CGFloat = 56
    private let chartTop: CGFloat = 158
    private let nameColumn: CGFloat = 300
    private let footerHeight: CGFloat = 76

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        heading.font = Typeface.serif(40)
        heading.textColor = Palette.ink
        clock.alignment = .right
        footnote.font = Typeface.text(13)
        footnote.textColor = Palette.softInk
        for button in [openButton, emptyButton] {
            button.bezelStyle = .rounded
            button.controlSize = .large
            button.target = self
            button.action = #selector(choose)
        }
        emptyTitle.font = Typeface.serif(28)
        emptyTitle.textColor = Palette.ink
        emptyTitle.alignment = .center
        emptyHint.font = Typeface.text(14)
        emptyHint.textColor = Palette.softInk
        emptyHint.alignment = .center
        emptyHint.maximumNumberOfLines = 3
        for view in [heading, clock, footnote, openButton, emptyTitle, emptyHint, emptyButton] as [NSView] { addSubview(view) }
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var isFlipped: Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        timer?.invalidate()
        guard window != nil else { return }
        // The bars are drawn from "now", so the clock and the end times move on while the window is open.
        timer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in self?.tick() }
    }

    private func tick() {
        guard !isHidden else { return }
        now = Date()
        needsLayout = true
        needsDisplay = true
    }

    /// Shows the unfinished videos, newest first, or a message when something went wrong.
    func reload(entries: [ResumeStore.Entry], message: (String, String)? = nil) {
        self.entries = entries.filter { $0.duration.isFinite && $0.duration > 0 }
        self.message = message
        now = Date()
        rows.forEach { $0.removeFromSuperview() }
        rows = []
        needsLayout = true
        needsDisplay = true
    }

    private var fittingRows: Int {
        max(1, Int((bounds.height - chartTop - 30 - footerHeight) / TonightRow.height))
    }

    private var showsChart: Bool { message == nil && !entries.isEmpty }

    override func layout() {
        super.layout()
        heading.stringValue = Tonight.heading(at: now)
        heading.sizeToFit()
        heading.frame.origin = NSPoint(x: side, y: 58)
        let count = entries.count
        let clockText = NSMutableAttributedString(string: "It's ", attributes: [.font: Typeface.figures(17, .medium), .foregroundColor: Palette.softInk])
        clockText.append(NSAttributedString(string: Tonight.clock(now), attributes: [.font: Typeface.figures(17, .semibold), .foregroundColor: Palette.now]))
        if showsChart {
            clockText.append(NSAttributedString(string: " · \(Tonight.countLabel(count))", attributes: [.font: Typeface.figures(17, .medium), .foregroundColor: Palette.softInk]))
        }
        clock.attributedStringValue = clockText
        clock.sizeToFit()
        clock.frame.origin = NSPoint(x: bounds.width - side - clock.frame.width, y: heading.frame.maxY - clock.frame.height - 8)

        let chart = showsChart
        footnote.isHidden = !chart
        openButton.isHidden = !chart
        emptyTitle.isHidden = chart
        emptyHint.isHidden = chart
        emptyButton.isHidden = chart

        openButton.sizeToFit()
        openButton.frame.origin = NSPoint(x: bounds.width - side - openButton.frame.width, y: bounds.height - 28 - openButton.frame.height)
        footnote.sizeToFit()
        footnote.frame.origin = NSPoint(x: side, y: openButton.frame.midY - footnote.frame.height / 2)

        if chart {
            layoutRows()
        } else {
            rows.forEach { $0.removeFromSuperview() }
            rows = []
            let (title, hint) = message ?? ("Nothing half-watched",
                                            "Open a video or drop one anywhere in this window. MP4, MOV and M4V work best, and subtitle files next to the video are picked up by themselves.")
            emptyTitle.stringValue = title
            emptyHint.stringValue = hint
            emptyButton.title = message == nil ? "Choose a video…" : "Choose another video…"
            emptyTitle.sizeToFit()
            let hintWidth = min(480, bounds.width - 2 * side)
            emptyHint.preferredMaxLayoutWidth = hintWidth
            let hintSize = emptyHint.sizeThatFits(NSSize(width: hintWidth, height: 200))
            emptyButton.sizeToFit()
            let total = emptyTitle.frame.height + 10 + hintSize.height + 22 + emptyButton.frame.height
            var y = max(chartTop, (bounds.height - total) / 2)
            emptyTitle.frame = NSRect(x: side, y: y, width: bounds.width - 2 * side, height: emptyTitle.frame.height)
            y += emptyTitle.frame.height + 10
            emptyHint.frame = NSRect(x: (bounds.width - hintWidth) / 2, y: y, width: hintWidth, height: hintSize.height)
            y += hintSize.height + 22
            emptyButton.frame.origin = NSPoint(x: (bounds.width - emptyButton.frame.width) / 2, y: y)
        }
    }

    private func layoutRows() {
        let shown = Array(entries.prefix(fittingRows))
        if rows.map(\.entry) != shown {
            rows.forEach { $0.removeFromSuperview() }
            rows = shown.map { entry in
                let row = TonightRow(entry: entry)
                row.onOpen = { [weak self] in self?.onOpen?($0) }
                row.onRemove = { [weak self] in self?.onRemove?($0) }
                addSubview(row)
                return row
            }
            rows.first?.isFirst = true
        }
        let rowWidth = bounds.width - 2 * side
        let labelRoom: CGFloat = rows.contains { $0.nextMinutes != nil } ? 330 : 190
        let longest = rows.map(\.totalMinutes).max() ?? 0
        let scale = CGFloat(Tonight.pointsPerMinute(longest: longest, width: Double(rowWidth - nameColumn - labelRoom)))
        for (index, row) in rows.enumerated() {
            row.frame = NSRect(x: side, y: chartTop + 34 + CGFloat(index) * TonightRow.height, width: rowWidth, height: TonightRow.height)
            row.place(axisX: nameColumn, scale: scale, now: now)
        }
        currentScale = scale
        needsDisplay = true
    }

    private var currentScale: CGFloat = 14

    /// The ruler: "Now" in amber, then a thin line at every half hour the bars reach.
    override func draw(_ dirtyRect: NSRect) {
        guard showsChart, !rows.isEmpty else { return }
        let axisX = side + nameColumn
        let top = chartTop
        let bottom = chartTop + 34 + CGFloat(rows.count) * TonightRow.height
        let span = Double((bounds.width - side - axisX) / currentScale)

        Palette.faint.setFill()
        for index in 1..<rows.count {
            NSRect(x: side, y: chartTop + 34 + CGFloat(index) * TonightRow.height, width: bounds.width - 2 * side, height: 1).fill()
        }
        let tickFont = Typeface.figures(13, .medium)
        for mark in Tonight.halfHours(after: now, within: span) {
            let x = axisX + CGFloat(mark.timeIntervalSince(now) / 60) * currentScale
            guard x < bounds.width - side - 30 else { continue }
            Palette.faint.setFill()
            NSRect(x: x, y: top + 16, width: 1, height: bottom - top - 16).fill()
            (Tonight.clock(mark) as NSString).draw(at: NSPoint(x: x + 7, y: top + 14),
                                                   withAttributes: [.font: tickFont, .foregroundColor: Palette.softInk])
        }
        Palette.now.setFill()
        NSRect(x: axisX, y: top, width: 2, height: bottom - top).fill()
        ("Now" as NSString).draw(at: NSPoint(x: axisX + 7, y: top - 2),
                                 withAttributes: [.font: Typeface.text(13, .semibold), .foregroundColor: Palette.now])
    }

    @objc private func choose() { onChoose?() }
}

/// The card at the end of a video: the next one in the folder starts by itself after a few seconds.
final class NextUpPanel: NSVisualEffectView {
    private let label = NSTextField(labelWithString: "Up next in this folder")
    private let name = NSTextField(labelWithString: "")
    private let countdown = NSTextField(labelWithString: "")
    private let playNow = NSButton(title: "Play now", target: nil, action: nil)
    private let stay = NSButton(title: "Not now", target: nil, action: nil)
    private var timer: Timer?
    private var secondsLeft = 0
    var onPlay: (() -> Void)?
    var onCancel: (() -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        material = .hudWindow
        blendingMode = .withinWindow
        state = .active
        wantsLayer = true
        layer?.cornerRadius = 16
        layer?.masksToBounds = true
        appearance = NSAppearance(named: .darkAqua)

        label.font = Typeface.text(12, .medium)
        label.textColor = Palette.softInk
        name.font = Typeface.text(18, .semibold)
        name.textColor = Palette.ink
        name.lineBreakMode = .byTruncatingMiddle
        countdown.font = Typeface.figures(12)
        countdown.textColor = Palette.softInk
        playNow.bezelStyle = .rounded
        playNow.keyEquivalent = "\r"
        playNow.target = self
        playNow.action = #selector(playPressed)
        stay.bezelStyle = .rounded
        stay.keyEquivalent = "\u{1b}"
        stay.target = self
        stay.action = #selector(cancelPressed)

        let buttons = NSStackView(views: [playNow, stay])
        buttons.spacing = 8
        let stack = NSStackView(views: [label, name, countdown, buttons])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 4
        stack.setCustomSpacing(12, after: countdown)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 18),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -18),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -16),
            widthAnchor.constraint(equalToConstant: 300),
        ])
        isHidden = true
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(next url: URL, seconds: Int) {
        name.stringValue = url.deletingPathExtension().lastPathComponent
        secondsLeft = seconds
        countdown.stringValue = seconds > 0 ? "Starts in \(seconds) seconds" : "Press Play now when you are ready"
        isHidden = false
        timer?.invalidate()
        guard seconds > 0 else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.secondsLeft -= 1
            if self.secondsLeft <= 0 { self.playPressed() } else {
                self.countdown.stringValue = self.secondsLeft == 1 ? "Starts in 1 second" : "Starts in \(self.secondsLeft) seconds"
            }
        }
    }

    func hide() {
        timer?.invalidate()
        timer = nil
        isHidden = true
    }

    @objc private func playPressed() { hide(); onPlay?() }
    @objc private func cancelPressed() { hide(); onCancel?() }
}

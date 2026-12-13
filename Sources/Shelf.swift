import AppKit
import AVFoundation

/// Still frames for the Continue watching cards, saved in Application Support so they appear at once next time.
enum Thumbnails {
    static var folder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Cozy Video Player/Thumbnails", isDirectory: true)
    }

    static func file(for path: String, position: Double) -> URL {
        folder.appendingPathComponent("\(stableKey(path))-\(Int(position)).jpg")
    }

    static func load(path: String, position: Double, completion: @escaping (NSImage?) -> Void) {
        let cached = file(for: path, position: position)
        if let image = NSImage(contentsOf: cached) {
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
            let manager = FileManager.default
            try? manager.createDirectory(at: folder, withIntermediateDirectories: true)
            let prefix = stableKey(path) + "-"
            for name in (try? manager.contentsOfDirectory(atPath: folder.path)) ?? [] where name.hasPrefix(prefix) {
                try? manager.removeItem(at: folder.appendingPathComponent(name))
            }
            try? data?.write(to: cached)
            let picture = NSImage(cgImage: image, size: .zero)
            DispatchQueue.main.async { completion(picture) }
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

/// One Continue watching card: the frame where you stopped, the name and the time left.
final class ShelfCard: NSView {
    let path: String
    var onOpen: ((String) -> Void)?
    var onRemove: ((String) -> Void)?

    private let picture = NSImageView()
    private let placeholder = NSView()
    private let name = NSTextField(labelWithString: "")
    private let meta = NSTextField(labelWithString: "")
    private let track = NSView()
    private let fill = NSView()
    private let progress: CGFloat
    private var hovering = false { didSet { refreshHighlight() } }
    static let width: CGFloat = 196

    init(entry: ResumeStore.Entry) {
        path = entry.path
        progress = entry.duration > 0 ? CGFloat(min(1, max(0, entry.position / entry.duration))) : 0
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 12

        placeholder.wantsLayer = true
        placeholder.layer?.backgroundColor = Palette.rgb(0x2A2530).cgColor
        placeholder.layer?.cornerRadius = 8
        picture.imageScaling = .scaleProportionallyUpOrDown
        picture.wantsLayer = true
        picture.layer?.cornerRadius = 8
        picture.layer?.masksToBounds = true

        let title = URL(fileURLWithPath: entry.path).deletingPathExtension().lastPathComponent
        name.stringValue = title
        name.font = .systemFont(ofSize: 13, weight: .semibold)
        name.textColor = Palette.rgb(0xF6E9D2)
        name.lineBreakMode = .byTruncatingTail
        name.maximumNumberOfLines = 1
        meta.stringValue = timeLeftLabel(position: entry.position, duration: entry.duration)
        meta.font = .systemFont(ofSize: 12)
        meta.textColor = Palette.rgb(0xC9B9A6)

        for bar in [track, fill] { bar.wantsLayer = true; bar.layer?.cornerRadius = 1.5 }
        track.layer?.backgroundColor = Palette.rgb(0xFFFFFF, 0.18).cgColor
        fill.layer?.backgroundColor = Palette.rgb(0xFFC56B).cgColor

        for view in [placeholder, picture, track, name, meta] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        fill.translatesAutoresizingMaskIntoConstraints = false
        track.addSubview(fill)
        let imageHeight = Self.width * 9 / 16
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: Self.width + 16),
            placeholder.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            placeholder.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            placeholder.widthAnchor.constraint(equalToConstant: Self.width),
            placeholder.heightAnchor.constraint(equalToConstant: imageHeight),
            picture.topAnchor.constraint(equalTo: placeholder.topAnchor),
            picture.leadingAnchor.constraint(equalTo: placeholder.leadingAnchor),
            picture.widthAnchor.constraint(equalTo: placeholder.widthAnchor),
            picture.heightAnchor.constraint(equalTo: placeholder.heightAnchor),
            track.topAnchor.constraint(equalTo: placeholder.bottomAnchor, constant: 8),
            track.leadingAnchor.constraint(equalTo: placeholder.leadingAnchor),
            track.widthAnchor.constraint(equalTo: placeholder.widthAnchor),
            track.heightAnchor.constraint(equalToConstant: 3),
            fill.leadingAnchor.constraint(equalTo: track.leadingAnchor),
            fill.topAnchor.constraint(equalTo: track.topAnchor),
            fill.bottomAnchor.constraint(equalTo: track.bottomAnchor),
            fill.widthAnchor.constraint(equalTo: track.widthAnchor, multiplier: max(0.02, progress)),
            name.topAnchor.constraint(equalTo: track.bottomAnchor, constant: 9),
            name.leadingAnchor.constraint(equalTo: placeholder.leadingAnchor),
            name.trailingAnchor.constraint(equalTo: placeholder.trailingAnchor),
            meta.topAnchor.constraint(equalTo: name.bottomAnchor, constant: 2),
            meta.leadingAnchor.constraint(equalTo: placeholder.leadingAnchor),
            meta.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
        ])

        let menu = NSMenu()
        let remove = NSMenuItem(title: "Remove from Continue Watching", action: #selector(removeSelf), keyEquivalent: "")
        remove.target = self
        menu.addItem(remove)
        self.menu = menu
        toolTip = entry.path

        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel("Continue \(title), \(meta.stringValue)")

        Thumbnails.load(path: entry.path, position: entry.position) { [weak self] image in
            self?.picture.image = image
        }
        refreshHighlight()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var acceptsFirstResponder: Bool { true }
    override func becomeFirstResponder() -> Bool { refreshHighlight(focused: true); return true }
    override func resignFirstResponder() -> Bool { refreshHighlight(focused: false); return true }

    private func refreshHighlight(focused: Bool? = nil) {
        let isFocused = focused ?? (window?.firstResponder === self)
        layer?.backgroundColor = (hovering || isFocused ? Palette.rgb(0xFFFFFF, 0.07) : .clear).cgColor
        layer?.borderWidth = isFocused ? 2 : 0
        layer?.borderColor = Palette.rgb(0xFFC56B).cgColor
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }

    override func mouseEntered(with event: NSEvent) { hovering = true; NSCursor.pointingHand.set() }
    override func mouseExited(with event: NSEvent) { hovering = false; NSCursor.arrow.set() }
    override func mouseUp(with event: NSEvent) {
        if bounds.contains(convert(event.locationInWindow, from: nil)) { onOpen?(path) }
    }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 36 || event.keyCode == 49 { onOpen?(path) } else { super.keyDown(with: event) }
    }
    override func accessibilityPerformPress() -> Bool { onOpen?(path); return true }

    @objc private func removeSelf() { onRemove?(path) }
}

/// "Continue watching": up to four cards, newest first.
final class ShelfView: NSView {
    private let heading = NSTextField(labelWithString: "Continue watching")
    private let row = NSStackView()
    var onOpen: ((String) -> Void)?
    var onRemove: ((String) -> Void)?
    static let maxCards = 4

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        heading.font = CozyType.serif(22, .semibold)
        heading.textColor = Palette.rgb(0xF6E9D2)
        row.orientation = .horizontal
        row.alignment = .top
        row.spacing = 6
        for view in [heading, row] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            heading.topAnchor.constraint(equalTo: topAnchor),
            heading.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            row.topAnchor.constraint(equalTo: heading.bottomAnchor, constant: 10),
            row.leadingAnchor.constraint(equalTo: leadingAnchor),
            row.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor),
            row.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// Shows the cards that still point at a file. Returns how many there are.
    @discardableResult
    func reload(from store: ResumeStore, fitting width: CGFloat) -> Int {
        row.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let fits = max(1, min(Self.maxCards, Int((width + 6) / (ShelfCard.width + 22))))
        let entries = store.entries().filter { FileManager.default.fileExists(atPath: $0.path) }.prefix(fits)
        for entry in entries {
            let card = ShelfCard(entry: entry)
            card.onOpen = { [weak self] in self?.onOpen?($0) }
            card.onRemove = { [weak self] in self?.onRemove?($0) }
            row.addArrangedSubview(card)
        }
        return entries.count
    }
}

/// Shown over the picture when an episode ends and the next one is in the same folder.
final class NextUpPanel: NSView {
    private let label = NSTextField(labelWithString: "Up next")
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
        wantsLayer = true
        layer?.backgroundColor = Palette.rgb(0x0E0C12, 0.94).cgColor
        layer?.cornerRadius = 14
        layer?.borderWidth = 1
        layer?.borderColor = Palette.rgb(0xFFFFFF, 0.12).cgColor
        appearance = NSAppearance(named: .darkAqua)

        label.font = .systemFont(ofSize: 12, weight: .medium)
        label.textColor = Palette.rgb(0xC9B9A6)
        name.font = CozyType.serif(18, .semibold)
        name.textColor = Palette.rgb(0xF6E9D2)
        name.lineBreakMode = .byTruncatingMiddle
        countdown.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        countdown.textColor = Palette.rgb(0xC9B9A6)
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

enum CozyType {
    static func serif(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont {
        let base = NSFont.systemFont(ofSize: size, weight: weight)
        guard let descriptor = base.fontDescriptor.withDesign(.serif) else { return base }
        return NSFont(descriptor: descriptor, size: size) ?? base
    }
}

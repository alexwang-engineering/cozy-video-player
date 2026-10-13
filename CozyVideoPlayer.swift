import Cocoa
import AVKit
import AVFoundation
import UniformTypeIdentifiers

private let supportedVideoExtensions: Set<String> = [
    "mp4", "m4v", "mov", "avi", "mkv", "webm"
]

final class CozyRootView: NSView {
    private let player = AVPlayer()
    private let playerView = AVPlayerView()
    private let openButton = NSButton(title: "Open Video", target: nil, action: nil)
    private let titleLabel = NSTextField(labelWithString: "Cozy Video Player")
    private let subtitleLabel = NSTextField(labelWithString: "Drop a local video here, or choose one from your Mac.")
    private let statusLabel = NSTextField(labelWithString: "Ready. Files stay local on this Mac.")
    private let hintLabel = NSTextField(labelWithString: "No video loaded yet")
    private let playerFrameView = NSView()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        registerForDraggedTypes([.fileURL])
        buildInterface()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        wantsLayer = true
        registerForDraggedTypes([.fileURL])
        buildInterface()
    }

    private func buildInterface() {
        titleLabel.font = NSFont.systemFont(ofSize: 34, weight: .heavy)
        titleLabel.textColor = NSColor(calibratedRed: 0.20, green: 0.12, blue: 0.07, alpha: 1)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        subtitleLabel.font = NSFont.systemFont(ofSize: 15, weight: .medium)
        subtitleLabel.textColor = NSColor(calibratedRed: 0.36, green: 0.27, blue: 0.22, alpha: 1)
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false

        openButton.bezelStyle = .rounded
        openButton.font = NSFont.systemFont(ofSize: 14, weight: .bold)
        openButton.target = self
        openButton.action = #selector(openVideoPanel)
        openButton.translatesAutoresizingMaskIntoConstraints = false

        playerFrameView.wantsLayer = true
        playerFrameView.layer?.backgroundColor = NSColor(calibratedRed: 0.10, green: 0.08, blue: 0.07, alpha: 1).cgColor
        playerFrameView.layer?.cornerRadius = 22
        playerFrameView.layer?.borderWidth = 1
        playerFrameView.layer?.borderColor = NSColor(calibratedRed: 0.58, green: 0.38, blue: 0.22, alpha: 0.45).cgColor
        playerFrameView.translatesAutoresizingMaskIntoConstraints = false

        playerView.player = player
        playerView.controlsStyle = .floating
        playerView.videoGravity = .resizeAspect
        playerView.wantsLayer = true
        playerView.layer?.cornerRadius = 16
        playerView.layer?.masksToBounds = true
        playerView.translatesAutoresizingMaskIntoConstraints = false

        hintLabel.font = NSFont.systemFont(ofSize: 21, weight: .bold)
        hintLabel.textColor = NSColor(calibratedWhite: 0.92, alpha: 0.82)
        hintLabel.alignment = .center
        hintLabel.translatesAutoresizingMaskIntoConstraints = false

        statusLabel.font = NSFont.monospacedSystemFont(ofSize: 12, weight: .medium)
        statusLabel.textColor = NSColor(calibratedRed: 0.28, green: 0.20, blue: 0.16, alpha: 1)
        statusLabel.translatesAutoresizingMaskIntoConstraints = false

        addSubview(titleLabel)
        addSubview(subtitleLabel)
        addSubview(openButton)
        addSubview(playerFrameView)
        addSubview(statusLabel)
        playerFrameView.addSubview(playerView)
        playerFrameView.addSubview(hintLabel)

        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 34),
            titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: 28),

            subtitleLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 8),
            subtitleLabel.trailingAnchor.constraint(lessThanOrEqualTo: openButton.leadingAnchor, constant: -20),

            openButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -34),
            openButton.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            openButton.widthAnchor.constraint(equalToConstant: 128),

            playerFrameView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 34),
            playerFrameView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -34),
            playerFrameView.topAnchor.constraint(equalTo: subtitleLabel.bottomAnchor, constant: 28),
            playerFrameView.bottomAnchor.constraint(equalTo: statusLabel.topAnchor, constant: -18),

            playerView.leadingAnchor.constraint(equalTo: playerFrameView.leadingAnchor, constant: 14),
            playerView.trailingAnchor.constraint(equalTo: playerFrameView.trailingAnchor, constant: -14),
            playerView.topAnchor.constraint(equalTo: playerFrameView.topAnchor, constant: 14),
            playerView.bottomAnchor.constraint(equalTo: playerFrameView.bottomAnchor, constant: -14),

            hintLabel.centerXAnchor.constraint(equalTo: playerFrameView.centerXAnchor),
            hintLabel.centerYAnchor.constraint(equalTo: playerFrameView.centerYAnchor),

            statusLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            statusLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -34),
            statusLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -22)
        ])
    }

    @objc func openVideoPanel() {
        let panel = NSOpenPanel()
        panel.title = "Choose a video"
        panel.prompt = "Open"
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = supportedVideoExtensions.compactMap { UTType(filenameExtension: $0) }

        if panel.runModal() == .OK, let url = panel.url {
            loadVideo(url)
        }
    }

    func loadVideo(_ url: URL) {
        guard url.isFileURL else {
            statusLabel.stringValue = "Only local files are supported in this player."
            return
        }

        let fileExtension = url.pathExtension.lowercased()
        guard supportedVideoExtensions.contains(fileExtension) else {
            statusLabel.stringValue = "Unsupported file type: .\(fileExtension). Try MP4, MOV, or M4V first."
            return
        }

        let item = AVPlayerItem(url: url)
        player.replaceCurrentItem(with: item)
        player.play()
        hintLabel.isHidden = true
        statusLabel.stringValue = "Playing: \(url.lastPathComponent)"
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        return videoURL(from: sender.draggingPasteboard) == nil ? [] : .copy
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard let url = videoURL(from: sender.draggingPasteboard) else {
            statusLabel.stringValue = "Drop a local MP4, MOV, M4V, AVI, MKV, or WEBM file."
            return false
        }
        loadVideo(url)
        return true
    }

    private func videoURL(from pasteboard: NSPasteboard) -> URL? {
        let urls = pasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL]

        return urls?.first { supportedVideoExtensions.contains($0.pathExtension.lowercased()) }
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        drawPaperBackground()
        drawWindowScene()
        drawDeskDetails()
        drawLampGlow()
    }

    private func drawPaperBackground() {
        let gradient = NSGradient(
            starting: NSColor(calibratedRed: 1.00, green: 0.96, blue: 0.88, alpha: 1),
            ending: NSColor(calibratedRed: 0.94, green: 0.80, blue: 0.63, alpha: 1)
        )
        gradient?.draw(in: bounds, angle: -35)

        NSColor(calibratedRed: 0.35, green: 0.20, blue: 0.10, alpha: 0.05).setFill()
        for index in stride(from: 0, to: Int(bounds.width), by: 18) {
            let path = NSBezierPath()
            path.move(to: NSPoint(x: CGFloat(index), y: 0))
            path.line(to: NSPoint(x: CGFloat(index) + 60, y: bounds.height))
            path.lineWidth = 1
            path.stroke()
        }
    }

    private func drawWindowScene() {
        let windowRect = NSRect(x: bounds.maxX - 245, y: bounds.maxY - 180, width: 190, height: 116)
        let frame = NSBezierPath(roundedRect: windowRect.insetBy(dx: -7, dy: -7), xRadius: 16, yRadius: 16)
        NSColor(calibratedRed: 0.42, green: 0.27, blue: 0.13, alpha: 0.22).setFill()
        frame.fill()

        let sky = NSGradient(
            starting: NSColor(calibratedRed: 0.64, green: 0.84, blue: 0.92, alpha: 0.85),
            ending: NSColor(calibratedRed: 0.92, green: 0.77, blue: 0.52, alpha: 0.8)
        )
        let pane = NSBezierPath(roundedRect: windowRect, xRadius: 13, yRadius: 13)
        sky?.draw(in: pane, angle: 90)

        drawHill(in: windowRect, yOffset: 28, color: NSColor(calibratedRed: 0.44, green: 0.64, blue: 0.34, alpha: 0.65))
        drawHill(in: windowRect, yOffset: 8, color: NSColor(calibratedRed: 0.28, green: 0.48, blue: 0.30, alpha: 0.58))

        NSColor(calibratedRed: 0.95, green: 0.89, blue: 0.62, alpha: 0.8).setFill()
        NSBezierPath(ovalIn: NSRect(x: windowRect.minX + 38, y: windowRect.maxY - 42, width: 20, height: 20)).fill()

        for point in [
            NSPoint(x: windowRect.maxX - 32, y: windowRect.maxY - 28),
            NSPoint(x: windowRect.maxX - 72, y: windowRect.maxY - 44),
            NSPoint(x: windowRect.minX + 92, y: windowRect.maxY - 25)
        ] {
            drawLeafCluster(at: point)
        }
    }

    private func drawHill(in rect: NSRect, yOffset: CGFloat, color: NSColor) {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: rect.minX, y: rect.minY + yOffset))
        path.curve(
            to: NSPoint(x: rect.maxX, y: rect.minY + yOffset + 10),
            controlPoint1: NSPoint(x: rect.minX + 58, y: rect.minY + yOffset + 42),
            controlPoint2: NSPoint(x: rect.maxX - 54, y: rect.minY + yOffset - 24)
        )
        path.line(to: NSPoint(x: rect.maxX, y: rect.minY))
        path.line(to: NSPoint(x: rect.minX, y: rect.minY))
        path.close()
        color.setFill()
        path.fill()
    }

    private func drawDeskDetails() {
        let bookRect = NSRect(x: 34, y: 34, width: 180, height: 76)
        let book = NSBezierPath(roundedRect: bookRect, xRadius: 13, yRadius: 13)
        NSColor(calibratedRed: 0.98, green: 0.90, blue: 0.74, alpha: 0.50).setFill()
        book.fill()

        NSColor(calibratedRed: 0.40, green: 0.27, blue: 0.17, alpha: 0.35).setStroke()
        for index in 0..<4 {
            let y = bookRect.minY + 18 + CGFloat(index) * 12
            let line = NSBezierPath()
            line.move(to: NSPoint(x: bookRect.minX + 18, y: y))
            line.line(to: NSPoint(x: bookRect.maxX - 18, y: y + CGFloat(index % 2) * 2))
            line.lineWidth = 1
            line.stroke()
        }

        drawFlower(at: NSPoint(x: bookRect.minX + 136, y: bookRect.minY + 48), color: NSColor(calibratedRed: 0.58, green: 0.42, blue: 0.72, alpha: 0.65))
        drawFlower(at: NSPoint(x: bookRect.minX + 112, y: bookRect.minY + 28), color: NSColor(calibratedRed: 0.85, green: 0.63, blue: 0.38, alpha: 0.68))
        drawLeafCluster(at: NSPoint(x: bookRect.minX + 156, y: bookRect.minY + 27))
    }

    private func drawLampGlow() {
        let lampCenter = NSPoint(x: bounds.maxX - 78, y: 68)

        for radius in stride(from: 170, through: 34, by: -34) {
            NSColor(calibratedRed: 1.0, green: 0.63, blue: 0.22, alpha: CGFloat(radius) / 2600).setFill()
            NSBezierPath(
                ovalIn: NSRect(
                    x: lampCenter.x - CGFloat(radius) / 2,
                    y: lampCenter.y - CGFloat(radius) / 2,
                    width: CGFloat(radius),
                    height: CGFloat(radius)
                )
            ).fill()
        }

        let lamp = NSBezierPath(roundedRect: NSRect(x: lampCenter.x - 20, y: lampCenter.y - 30, width: 40, height: 60), xRadius: 16, yRadius: 22)
        NSColor(calibratedRed: 0.94, green: 0.57, blue: 0.23, alpha: 0.75).setFill()
        lamp.fill()
        NSColor(calibratedRed: 0.38, green: 0.22, blue: 0.11, alpha: 0.55).setStroke()
        lamp.lineWidth = 2
        lamp.stroke()
    }

    private func drawFlower(at point: NSPoint, color: NSColor) {
        color.setFill()
        for angle in stride(from: 0.0, to: 360.0, by: 72.0) {
            let radians = angle * .pi / 180
            let rect = NSRect(
                x: point.x + cos(radians) * 6 - 4,
                y: point.y + sin(radians) * 6 - 4,
                width: 8,
                height: 8
            )
            NSBezierPath(ovalIn: rect).fill()
        }
        NSColor(calibratedRed: 0.84, green: 0.65, blue: 0.20, alpha: 0.78).setFill()
        NSBezierPath(ovalIn: NSRect(x: point.x - 3, y: point.y - 3, width: 6, height: 6)).fill()
    }

    private func drawLeafCluster(at point: NSPoint) {
        let colors = [
            NSColor(calibratedRed: 0.34, green: 0.56, blue: 0.29, alpha: 0.62),
            NSColor(calibratedRed: 0.50, green: 0.69, blue: 0.36, alpha: 0.56),
            NSColor(calibratedRed: 0.26, green: 0.45, blue: 0.25, alpha: 0.55)
        ]

        for index in 0..<9 {
            colors[index % colors.count].setFill()
            let x = point.x + CGFloat((index % 3) * 10) - 10
            let y = point.y + CGFloat((index / 3) * 8) - 8
            let leaf = NSBezierPath(ovalIn: NSRect(x: x, y: y, width: 14, height: 7))
            leaf.fill()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var window: NSWindow?
    private var rootView: CozyRootView?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        buildMenu()

        let root = CozyRootView(frame: NSRect(x: 0, y: 0, width: 980, height: 680))
        let window = NSWindow(
            contentRect: root.frame,
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Cozy Video Player"
        window.minSize = NSSize(width: 720, height: 500)
        window.contentView = root
        window.center()
        window.makeKeyAndOrderFront(nil)

        self.rootView = root
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func application(_ sender: NSApplication, openFiles filenames: [String]) {
        guard let filename = filenames.first else {
            sender.reply(toOpenOrPrint: .failure)
            return
        }
        rootView?.loadVideo(URL(fileURLWithPath: filename))
        sender.reply(toOpenOrPrint: .success)
    }

    @objc private func openVideoPanelFromMenu() {
        rootView?.openVideoPanel()
    }

    private func buildMenu() {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(NSMenuItem(title: "Quit Cozy Video Player", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        let fileMenuItem = NSMenuItem()
        let fileMenu = NSMenu(title: "File")
        let openItem = NSMenuItem(title: "Open Video...", action: #selector(openVideoPanelFromMenu), keyEquivalent: "o")
        openItem.target = self
        fileMenu.addItem(openItem)
        fileMenuItem.submenu = fileMenu
        mainMenu.addItem(fileMenuItem)

        NSApp.mainMenu = mainMenu
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()

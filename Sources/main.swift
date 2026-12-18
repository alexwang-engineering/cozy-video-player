import Cocoa
import UniformTypeIdentifiers

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSMenuItemValidation, NSWindowDelegate {
    private var window: NSWindow?
    private var root: RootView?
    private let recent = RecentFiles()
    private var pendingFile: URL?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        Prefs.register()
        buildMenu()

        let root = RootView(frame: NSRect(x: 0, y: 0, width: 1160, height: 740))
        let window = NSWindow(contentRect: root.frame,
                              styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.title = "Tonight"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.appearance = NSAppearance(named: .darkAqua)
        window.backgroundColor = Palette.skyDeep
        window.minSize = NSSize(width: 820, height: 560)
        window.collectionBehavior.insert(.fullScreenPrimary)
        window.contentView = root
        window.delegate = self
        window.setFrameAutosaveName("TonightMainWindow")
        if !window.setFrameUsingName("TonightMainWindow") { window.center() }
        window.makeKeyAndOrderFront(nil)

        self.root = root
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        if let pendingFile { root.loadVideo(pendingFile) }
        pendingFile = nil
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationWillTerminate(_ notification: Notification) {
        root?.rememberPosition()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard let url = urls.first else { return }
        if let root { root.loadVideo(url) } else { pendingFile = url }
    }

    // MARK: Menus

    private func item(_ title: String, _ action: Selector?, _ key: String = "", _ modifiers: NSEvent.ModifierFlags = [.command]) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = modifiers
        item.target = self
        return item
    }

    private func arrow(_ code: Int) -> String {
        String(Character(UnicodeScalar(code)!))
    }

    private func buildMenu() {
        let main = NSMenu()

        let appMenu = NSMenu()
        appMenu.addItem(item("About Tonight", #selector(showAbout)))
        appMenu.addItem(.separator())
        let hide = NSMenuItem(title: "Hide Tonight", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(hide)
        appMenu.addItem(.separator())
        appMenu.addItem(NSMenuItem(title: "Quit Tonight", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        add(appMenu, to: main)

        let file = NSMenu(title: "File")
        file.addItem(item("Open Video…", #selector(openVideo), "o"))
        let recentItem = NSMenuItem(title: "Open Recent", action: nil, keyEquivalent: "")
        let recentMenu = NSMenu(title: "Open Recent")
        recentMenu.delegate = self
        recentItem.submenu = recentMenu
        file.addItem(recentItem)
        file.addItem(item("Back to Tonight", #selector(closeVideo), "\u{8}"))
        file.addItem(.separator())
        file.addItem(NSMenuItem(title: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))
        add(file, to: main)

        let playback = NSMenu(title: "Playback")
        playback.addItem(item("Play or Pause", #selector(togglePlay), " ", []))
        playback.addItem(item("Back 10 Seconds", #selector(skipBack), arrow(NSLeftArrowFunctionKey), []))
        playback.addItem(item("Forward 10 Seconds", #selector(skipForward), arrow(NSRightArrowFunctionKey), []))
        playback.addItem(.separator())
        playback.addItem(item("Volume Up", #selector(volumeUp), arrow(NSUpArrowFunctionKey), []))
        playback.addItem(item("Volume Down", #selector(volumeDown), arrow(NSDownArrowFunctionKey), []))
        playback.addItem(.separator())
        let speedItem = NSMenuItem(title: "Speed", action: nil, keyEquivalent: "")
        let speedMenu = NSMenu(title: "Speed")
        for (index, speed) in Playback.speeds.enumerated() {
            let entry = item(Playback.speedLabel(speed), #selector(chooseSpeed(_:)), "", [])
            entry.tag = index
            speedMenu.addItem(entry)
        }
        speedItem.submenu = speedMenu
        playback.addItem(speedItem)
        playback.addItem(.separator())
        playback.addItem(item("Next Video in Folder", #selector(playNextInFolder), arrow(NSRightArrowFunctionKey), [.command]))
        playback.addItem(item("Play Next Episode Automatically", #selector(toggleAutoNext), "", []))
        add(playback, to: main)

        let subtitles = NSMenu(title: "Subtitles")
        subtitles.addItem(item("Choose Subtitle File…", #selector(chooseSubtitles), "s", [.command, .shift]))
        subtitles.addItem(item("Subtitles Off", #selector(subtitlesOff), "", []))
        subtitles.addItem(.separator())
        subtitles.addItem(item("Bigger Subtitles", #selector(biggerSubtitles), "+", [.command, .shift]))
        subtitles.addItem(item("Smaller Subtitles", #selector(smallerSubtitles), "-", [.command, .shift]))
        subtitles.addItem(.separator())
        let embeddedItem = NSMenuItem(title: "Subtitles in the Video", action: nil, keyEquivalent: "")
        let embedded = NSMenu(title: "Subtitles in the Video")
        embedded.delegate = self
        embeddedItem.submenu = embedded
        subtitles.addItem(embeddedItem)
        add(subtitles, to: main)

        let audio = NSMenu(title: "Audio")
        audio.delegate = self
        add(audio, to: main)

        let view = NSMenu(title: "View")
        view.addItem(item("Fill the Window with the Picture's Light", #selector(toggleRoomLight), "", []))
        view.addItem(.separator())
        view.addItem(NSMenuItem(title: "Enter Full Screen", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f"))
        view.items.last?.keyEquivalentModifierMask = [.command, .control]
        add(view, to: main)

        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(NSMenuItem(title: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m"))
        add(windowMenu, to: main)
        NSApp.windowsMenu = windowMenu

        NSApp.mainMenu = main
    }

    private func add(_ menu: NSMenu, to main: NSMenu) {
        let holder = NSMenuItem()
        holder.submenu = menu
        main.addItem(holder)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        if menu.title == "Audio" { fillAudio(menu); return }
        if menu.title == "Subtitles in the Video" { fillEmbeddedSubtitles(menu); return }
        guard menu.title == "Open Recent" else { return }
        menu.removeAllItems()
        let paths = recent.paths.filter { FileManager.default.fileExists(atPath: $0) }
        if paths.isEmpty {
            let none = NSMenuItem(title: "No recent videos", action: nil, keyEquivalent: "")
            none.isEnabled = false
            menu.addItem(none)
            return
        }
        for path in paths {
            let entry = item((path as NSString).lastPathComponent, #selector(openRecent(_:)), "", [])
            entry.representedObject = path
            entry.toolTip = path
            menu.addItem(entry)
        }
        menu.addItem(.separator())
        menu.addItem(item("Clear Menu", #selector(clearRecent), "", []))
    }

    private func fillAudio(_ menu: NSMenu) {
        menu.removeAllItems()
        let choices = root?.audioChoices ?? []
        if choices.isEmpty {
            let none = NSMenuItem(title: root?.hasVideo == true ? "Only One Soundtrack" : "No Video Open", action: nil, keyEquivalent: "")
            none.isEnabled = false
            menu.addItem(none)
            return
        }
        for (i, choice) in choices.enumerated() {
            let entry = item(choice.name, #selector(chooseAudio(_:)), "", [])
            entry.tag = i
            entry.state = choice.playing ? .on : .off
            menu.addItem(entry)
        }
    }

    private func fillEmbeddedSubtitles(_ menu: NSMenu) {
        menu.removeAllItems()
        let choices = root?.embeddedSubtitleChoices ?? []
        if choices.isEmpty {
            let none = NSMenuItem(title: root?.hasVideo == true ? "None in This Video" : "No Video Open", action: nil, keyEquivalent: "")
            none.isEnabled = false
            menu.addItem(none)
            return
        }
        for (i, choice) in choices.enumerated() {
            let entry = item(choice.name, #selector(chooseEmbeddedSubtitles(_:)), "", [])
            entry.tag = i
            entry.state = choice.showing ? .on : .off
            menu.addItem(entry)
        }
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        let playbackActions: [Selector] = [#selector(togglePlay), #selector(skipBack), #selector(skipForward),
                                           #selector(closeVideo), #selector(chooseSubtitles)]
        if let action = menuItem.action, playbackActions.contains(action) { return root?.hasVideo ?? false }
        switch menuItem.action {
        case #selector(playNextInFolder): return root?.hasNextInFolder ?? false
        case #selector(subtitlesOff):
            menuItem.state = root?.subtitleFile == nil ? .on : .off
            return root?.hasVideo ?? false
        case #selector(toggleRoomLight): menuItem.state = Prefs.flag(Prefs.roomLight) ? .on : .off
        case #selector(toggleAutoNext): menuItem.state = Prefs.flag(Prefs.autoNext) ? .on : .off
        default: break
        }
        if menuItem.action == #selector(chooseSpeed(_:)) {
            menuItem.state = Playback.speeds[menuItem.tag] == (root?.speed ?? 1) ? .on : .off
        }
        return true
    }

    // MARK: Actions

    @objc private func showAbout() {
        NSApp.orderFrontStandardAboutPanel(options: [
            .credits: NSAttributedString(string: "A video player for the evening. It shows what you can finish tonight, and while you watch, the picture\u{2019}s light fills the window. It only opens files on this Mac.",
                                         attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.labelColor]),
        ])
    }

    @objc private func openVideo() { root?.openVideoPanel() }
    @objc private func openRecent(_ sender: NSMenuItem) {
        if let path = sender.representedObject as? String { root?.loadVideo(URL(fileURLWithPath: path)) }
    }
    @objc private func clearRecent() { recent.clear() }
    @objc private func togglePlay() { root?.togglePlay() }
    @objc private func skipBack() { root?.skipBack() }
    @objc private func skipForward() { root?.skipForward() }
    @objc private func volumeUp() { root?.volumeUp() }
    @objc private func volumeDown() { root?.volumeDown() }
    @objc private func chooseSpeed(_ sender: NSMenuItem) { root?.setSpeed(Playback.speeds[sender.tag]) }
    @objc private func closeVideo() { root?.closeVideo() }
    @objc private func chooseAudio(_ sender: NSMenuItem) { root?.chooseAudio(sender.tag) }
    @objc private func chooseEmbeddedSubtitles(_ sender: NSMenuItem) { root?.chooseEmbeddedSubtitles(sender.tag) }
    @objc private func playNextInFolder() { root?.playNextInFolder() }
    @objc private func toggleAutoNext() { Prefs.toggle(Prefs.autoNext) }
    @objc private func toggleRoomLight() { Prefs.toggle(Prefs.roomLight); root?.preferencesChanged() }
    @objc private func chooseSubtitles() { root?.chooseSubtitleFile() }
    @objc private func subtitlesOff() { root?.subtitlesOff() }
    @objc private func biggerSubtitles() { root?.changeSubtitleSize(by: 0.1) }
    @objc private func smallerSubtitles() { root?.changeSubtitleSize(by: -0.1) }

    func windowWillEnterFullScreen(_ notification: Notification) { root?.setFullScreen(true) }
    func windowWillExitFullScreen(_ notification: Notification) { root?.setFullScreen(false) }
}

/// Writes a picture of the window to a PNG without opening it: `--snapshot out.png [--evening]`.
func writeSnapshot(to path: String, evening: Bool) -> Int32 {
    _ = NSApplication.shared
    Prefs.register()
    // `--evening` is still accepted; the app has one look now, the evening one.
    _ = evening
    let view = RootView(frame: NSRect(x: 0, y: 0, width: 1160, height: 740))
    guard let data = view.pngSnapshot() else {
        print("Could not draw the window.")
        return 1
    }
    do {
        try data.write(to: URL(fileURLWithPath: path))
        print("Wrote \(path)")
        return 0
    } catch {
        print("Could not write \(path): \(error.localizedDescription)")
        return 1
    }
}

let arguments = CommandLine.arguments
if arguments.contains("--self-test") {
    exit(SelfTest.run())
}
if let index = arguments.firstIndex(of: "--snapshot"), index + 1 < arguments.count {
    exit(writeSnapshot(to: arguments[index + 1], evening: arguments.contains("--evening")))
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()

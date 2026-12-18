import Cocoa
import AVFoundation

/// Playback → Go to Time… (⌘J): type a time such as 1:23:45, 12:30 or 90 and the video goes there.
enum GoToTime {
    /// Seconds for "h:mm:ss", "m:ss" or plain seconds; nil for anything else.
    static func seconds(from text: String) -> Double? {
        // a Chinese or Japanese input method types full-width "１２：３０": read it as 12:30
        let parts = text.precomposedStringWithCompatibilityMapping.trimmingCharacters(in: .whitespaces).split(separator: ":", omittingEmptySubsequences: false)
        guard (1...3).contains(parts.count) else { return nil }
        var total = 0.0
        for (index, part) in parts.enumerated() {
            guard let value = Double(part), value >= 0, value.isFinite else { return nil }
            if index > 0, value >= 60 { return nil }   // "1:75" is a typo, not 2:15
            total = total * 60 + value
        }
        return total
    }

    /// Adds the item to the Playback menu, after Forward 10 Seconds. It is on only while a video is open.
    static func install(in main: NSMenu, root: @escaping () -> RootView?) {
        guard let playback = main.items.compactMap(\.submenu).first(where: { $0.title == "Playback" }) else { return }
        let handler = Handler(root: root)
        let item = NSMenuItem(title: "Go to Time…", action: #selector(Handler.ask), keyEquivalent: "j")
        item.target = handler
        item.representedObject = handler   // the menu item keeps its handler alive
        let after = playback.items.firstIndex { $0.title == "Forward 10 Seconds" } ?? playback.items.count - 1
        playback.insertItem(item, at: after + 1)
    }

    final class Handler: NSObject, NSMenuItemValidation {
        let root: () -> RootView?
        init(root: @escaping () -> RootView?) { self.root = root }
        @objc func ask() { root()?.askForTime() }
        func validateMenuItem(_ menuItem: NSMenuItem) -> Bool { root()?.hasVideo ?? false }
    }
}

extension RootView {
    func askForTime() {
        guard let item = player.currentItem else { return }
        let duration = item.duration.seconds
        let field = NSTextField(string: formatTime(player.currentTime().seconds))
        field.frame = NSRect(x: 0, y: 0, width: 200, height: 24)
        let alert = NSAlert()
        alert.messageText = "Go to Time"
        alert.informativeText = duration.isFinite ? "Somewhere between 0:00 and \(formatTime(duration))." : "For example 12:30."
        alert.accessoryView = field
        alert.addButton(withTitle: "Go")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        // Modal, not a sheet: while it is up the Playback menu's bare-key shortcuts (Space, the arrows)
        // are switched off, so the arrows move the cursor in the box instead of skipping the video.
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        go(to: field.stringValue, duration: duration)
    }

    private func go(to text: String, duration: Double) {
        guard let seconds = GoToTime.seconds(from: text) else { note("\u{201C}\(text)\u{201D} is not a time"); return }
        guard !duration.isFinite || seconds <= duration else { note("The video is only \(formatTime(duration)) long"); return }
        player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        note("Went to \(formatTime(seconds))")
    }
}

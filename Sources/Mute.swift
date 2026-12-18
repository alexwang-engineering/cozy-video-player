import AppKit
import AVFoundation

/// Mute ⌥⌘↓ in the Playback menu. Volume Up and Down unmute, as they did before.
enum MuteItem {
    /// "Mute" ⌥⌘↓, after Volume Down in the Playback menu.
    static func install(in main: NSMenu, root: @escaping () -> RootView?) {
        guard let playback = main.items.compactMap(\.submenu).first(where: { $0.title == "Playback" }) else { return }
        let handler = Handler(root: root)
        let item = NSMenuItem(title: "Mute", action: #selector(Handler.toggle), keyEquivalent: String(Character(UnicodeScalar(NSDownArrowFunctionKey)!)))
        item.keyEquivalentModifierMask = [.command, .option]
        item.target = handler
        item.representedObject = handler   // the menu item keeps its handler alive
        let after = playback.items.firstIndex { $0.title == "Volume Down" } ?? playback.items.count - 1
        playback.insertItem(item, at: after + 1)
    }

    final class Handler: NSObject, NSMenuItemValidation {
        let root: () -> RootView?
        init(root: @escaping () -> RootView?) { self.root = root }
        @objc func toggle() { root()?.toggleMute() }
        func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
            menuItem.state = root()?.player.isMuted == true ? .on : .off
            return root()?.hasVideo ?? false   // with no video open the key would mute the next one unseen
        }
    }
}

extension RootView {
    func toggleMute() {
        player.isMuted.toggle()
        note(player.isMuted ? "Muted" : "Volume \(Int((player.volume * 100).rounded()))%")
    }
}

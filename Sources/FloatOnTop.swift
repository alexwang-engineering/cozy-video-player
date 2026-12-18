import Cocoa

/// Window → Float on Top: keeps the video above other windows, for watching while doing
/// something else. Remembered between launches.
final class FloatOnTop: NSObject, NSMenuItemValidation {
    static let key = "floatOnTop"
    private weak var window: NSWindow?

    func apply(to window: NSWindow) {
        self.window = window
        window.level = Self.level(UserDefaults.standard.bool(forKey: Self.key))
    }

    static func level(_ on: Bool) -> NSWindow.Level { on ? .floating : .normal }

    func menuItem() -> NSMenuItem {
        let item = NSMenuItem(title: "Float on Top", action: #selector(toggle), keyEquivalent: "")
        item.target = self
        return item
    }

    @objc func toggle() {
        let on = !UserDefaults.standard.bool(forKey: Self.key)
        UserDefaults.standard.set(on, forKey: Self.key)
        window?.level = Self.level(on)
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        menuItem.state = UserDefaults.standard.bool(forKey: Self.key) ? .on : .off
        return window != nil
    }
}

import Cocoa

extension TonightRow {
    /// The row's right-click item that shows the video in Finder.
    func showInFinderItem() -> NSMenuItem {
        let item = NSMenuItem(title: "Show in Finder", action: #selector(showInFinder), keyEquivalent: "")
        item.target = self
        return item
    }

    @objc private func showInFinder() {
        guard let target = Self.finderTarget(entry.path) else { NSSound.beep(); return }
        NSWorkspace.shared.activateFileViewerSelecting([target])
    }

    /// The video itself, or, if it has been moved or deleted, the nearest folder above it that is still there.
    static func finderTarget(_ path: String, files: FileManager = .default) -> URL? {
        var url = URL(fileURLWithPath: path)
        while !files.fileExists(atPath: url.path) {
            let parent = url.deletingLastPathComponent()
            if parent.path == url.path { return nil }
            url = parent
        }
        return url
    }
}

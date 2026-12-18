import AppKit
import AVFoundation

/// One chapter stored in a video: its title and where it starts.
struct Chapter: Equatable {
    let title: String
    let start: Double

    /// The chapter playing at a time: the last one that has started.
    static func current(at seconds: Double, in chapters: [Chapter]) -> Int? {
        chapters.lastIndex { $0.start <= seconds + 0.25 }
    }

    /// Chapters in this Mac's languages, else in whatever language the file has them.
    static func load(from asset: AVAsset) async -> [Chapter] {
        var groups = (try? await asset.loadChapterMetadataGroups(bestMatchingPreferredLanguages: Locale.preferredLanguages)) ?? []
        if groups.isEmpty, let locale = try? await asset.load(.availableChapterLocales).first {
            groups = (try? await asset.loadChapterMetadataGroups(withTitleLocale: locale, containingItemsWithCommonKeys: [])) ?? []
        }
        var chapters: [Chapter] = []
        for (i, group) in groups.enumerated() {
            let title = try? await AVMetadataItem.metadataItems(from: group.items, filteredByIdentifier: .commonIdentifierTitle)
                .first?.load(.stringValue)
            let name = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            chapters.append(Chapter(title: name.isEmpty ? "Chapter \(i + 1)" : name, start: group.timeRange.start.seconds))
        }
        return chapters
    }
}

/// Playback → Chapters: lists the open video's chapters and jumps to the one chosen.
final class ChaptersMenu: NSObject, NSMenuDelegate {
    let menu = NSMenu(title: "Chapters")
    private let player: () -> AVPlayer?
    private var loaded: (item: AVPlayerItem, chapters: [Chapter])?

    init(player: @escaping () -> AVPlayer?) {
        self.player = player
        super.init()
        menu.delegate = self
    }

    func menuNeedsUpdate(_ menu: NSMenu) { fill() }

    private func fill() {
        menu.removeAllItems()
        guard let player = player(), let item = player.currentItem else { return placeholder("No Video Open") }
        guard let loaded, loaded.item === item else {
            placeholder("Looking for Chapters…")
            Task { @MainActor [weak self] in
                let chapters = await Chapter.load(from: item.asset)
                self?.loaded = (item, chapters)
                self?.fill()
            }
            return
        }
        guard !loaded.chapters.isEmpty else { return placeholder("No Chapters in This Video") }
        let playing = Chapter.current(at: player.currentTime().seconds, in: loaded.chapters)
        for (i, chapter) in loaded.chapters.enumerated() {
            let entry = NSMenuItem(title: "\(chapter.title)    \(formatTime(chapter.start))", action: #selector(jump(_:)), keyEquivalent: "")
            entry.target = self
            entry.tag = i
            entry.state = i == playing ? .on : .off
            menu.addItem(entry)
        }
    }

    private func placeholder(_ title: String) {
        let none = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        none.isEnabled = false
        menu.addItem(none)
    }

    @objc private func jump(_ sender: NSMenuItem) {
        guard let player = player(), let loaded, loaded.item === player.currentItem,
              loaded.chapters.indices.contains(sender.tag) else { return }
        let start = CMTime(seconds: loaded.chapters[sender.tag].start, preferredTimescale: 600)
        player.seek(to: start, toleranceBefore: .zero, toleranceAfter: .zero)
    }
}

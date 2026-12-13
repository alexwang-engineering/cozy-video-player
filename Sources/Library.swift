import Foundation

// Everything in this file is plain logic with no windows or players in it,
// so the self-test can check it without opening the app.

enum VideoKind {
    /// Containers macOS plays reliably.
    static let wellSupported: Set<String> = ["mp4", "m4v", "mov"]
    /// Containers that open, but only when macOS can decode what is inside.
    static let mayWork: Set<String> = ["avi", "mkv", "webm"]
    static let all: Set<String> = wellSupported.union(mayWork)

    static func isVideo(_ url: URL) -> Bool {
        url.isFileURL && all.contains(url.pathExtension.lowercased())
    }
}

enum Playback {
    static let speeds: [Float] = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]
    static let skipSeconds: Double = 10
    static let volumeStep: Float = 0.1

    static func speedLabel(_ speed: Float) -> String {
        speed == 1.0 ? "Normal" : String(format: "%g×", speed)
    }

    /// Volume after one step up or down, kept between silent and full.
    static func steppedVolume(_ volume: Float, up: Bool) -> Float {
        let next = volume + (up ? volumeStep : -volumeStep)
        return min(1, max(0, (next * 10).rounded() / 10))
    }

    /// Where a skip lands, kept inside the video.
    static func skipTarget(from position: Double, by seconds: Double, duration: Double) -> Double {
        let upper = duration.isFinite && duration > 0 ? duration : .greatestFiniteMagnitude
        return min(upper, max(0, position + seconds))
    }
}

/// "2:03" or "1:02:03".
func formatTime(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds >= 0 else { return "0:00" }
    let total = Int(seconds.rounded(.down))
    let h = total / 3600, m = (total % 3600) / 60, s = total % 60
    return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
}

/// Remembers where each video was stopped, so it can carry on from there.
struct ResumeStore {
    static let key = "resumePositions"
    static let limit = 200
    let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    /// A position is worth keeping once the video has really started and has not nearly finished.
    static func isWorthKeeping(position: Double, duration: Double) -> Bool {
        guard position.isFinite, duration.isFinite, duration > 0 else { return false }
        return position >= 5 && duration - position >= 15
    }

    private var table: [String: [String: Double]] {
        defaults.dictionary(forKey: Self.key) as? [String: [String: Double]] ?? [:]
    }

    func position(for url: URL) -> Double? {
        table[url.path]?["position"]
    }

    func save(position: Double, duration: Double, for url: URL, now: Date = Date()) {
        var entries = table
        if Self.isWorthKeeping(position: position, duration: duration) {
            entries[url.path] = ["position": position, "savedAt": now.timeIntervalSince1970]
        } else {
            entries[url.path] = nil
        }
        if entries.count > Self.limit {
            let oldestFirst = entries.sorted { ($0.value["savedAt"] ?? 0) < ($1.value["savedAt"] ?? 0) }
            for (path, _) in oldestFirst.prefix(entries.count - Self.limit) { entries[path] = nil }
        }
        defaults.set(entries, forKey: Self.key)
    }

    func forget(_ url: URL) {
        var entries = table
        entries[url.path] = nil
        defaults.set(entries, forKey: Self.key)
    }
}

/// The last few videos opened, newest first.
struct RecentFiles {
    static let key = "recentFiles"
    static let limit = 8
    let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    var paths: [String] { defaults.stringArray(forKey: Self.key) ?? [] }

    func note(_ url: URL) {
        var list = paths.filter { $0 != url.path }
        list.insert(url.path, at: 0)
        defaults.set(Array(list.prefix(Self.limit)), forKey: Self.key)
    }

    func clear() { defaults.removeObject(forKey: Self.key) }
}

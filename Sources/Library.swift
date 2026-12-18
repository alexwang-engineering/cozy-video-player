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
        url.isFileURL && isVideoName(url.lastPathComponent)
    }

    static func isVideoName(_ name: String) -> Bool {
        !name.hasPrefix(".") && all.contains((name as NSString).pathExtension.lowercased())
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

/// "23 min left", "1 hr 5 min left", "Under a minute left". Without a known length: "Stopped at 12:03".
func timeLeftLabel(position: Double, duration: Double) -> String {
    guard duration.isFinite, duration > 0, position.isFinite else { return "Stopped at \(formatTime(position))" }
    let left = max(0, duration - position)
    if left < 60 { return "Under a minute left" }
    let minutes = Int((left / 60).rounded())
    if minutes < 60 { return "\(minutes) min left" }
    let h = minutes / 60, m = minutes % 60
    return m == 0 ? "\(h) hr left" : "\(h) hr \(m) min left"
}

/// A short key that stays the same between launches (Swift's own hashValue changes every launch).
func stableKey(_ text: String) -> String {
    var hash: UInt64 = 0xcbf29ce484222325
    for byte in text.utf8 {
        hash ^= UInt64(byte)
        hash &*= 0x100000001b3
    }
    return String(hash, radix: 16)
}

/// Remembers where each video was stopped, so it can carry on from there.
struct ResumeStore {
    static let key = "resumePositions"
    static let limit = 200
    let defaults: UserDefaults

    struct Entry: Equatable {
        let path: String
        let position: Double
        let duration: Double
        let savedAt: Double
    }

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    /// A position is worth keeping once the video has really started and has not nearly finished.
    static func isWorthKeeping(position: Double, duration: Double) -> Bool {
        guard position.isFinite, duration.isFinite, duration > 0 else { return false }
        return position >= 5 && duration - position >= 15
    }

    private var table: [String: [String: Double]] {
        defaults.dictionary(forKey: Self.key) as? [String: [String: Double]] ?? [:]
    }

    /// The same file can arrive as /tmp/… or /private/tmp/…, or through an alias folder; one key for all of them.
    static func key(_ url: URL) -> String { url.resolvingSymlinksInPath().path }

    func position(for url: URL) -> Double? {
        let entries = table
        return (entries[Self.key(url)] ?? entries[url.path])?["position"]
    }

    func save(position: Double, duration: Double, for url: URL, now: Date = Date()) {
        var entries = table
        entries[url.path] = nil
        if Self.isWorthKeeping(position: position, duration: duration) {
            entries[Self.key(url)] = ["position": position, "duration": duration, "savedAt": now.timeIntervalSince1970]
        } else {
            entries[Self.key(url)] = nil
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
        entries[Self.key(url)] = nil
        defaults.set(entries, forKey: Self.key)
    }

    /// Unfinished videos, most recently watched first.
    func entries() -> [Entry] {
        table.compactMap { path, values in
            guard let position = values["position"] else { return nil }
            return Entry(path: path, position: position, duration: values["duration"] ?? 0, savedAt: values["savedAt"] ?? 0)
        }
        .sorted { $0.savedAt > $1.savedAt }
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

/// The next episode: the next video in the same folder, in the order Finder shows them.
enum Series {
    static func next(after current: String, in names: [String]) -> String? {
        let videos = names.filter(VideoKind.isVideoName)
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        guard let index = videos.firstIndex(of: current), index + 1 < videos.count else { return nil }
        return videos[index + 1]
    }

    static func next(after url: URL) -> URL? {
        let folder = url.deletingLastPathComponent()
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path),
              let name = next(after: url.lastPathComponent, in: names) else { return nil }
        return folder.appendingPathComponent(name)
    }
}

struct SubtitleCue: Equatable {
    let start: Double
    let end: Double
    let text: String
}

/// Reads .srt and .vtt subtitle files.
enum Subtitles {
    static let extensions: Set<String> = ["srt", "vtt"]

    /// Turns the bytes of a subtitle file into text, trying the encodings subtitle files are usually saved in.
    static func decode(_ data: Data) -> String? {
        if data.starts(with: [0xEF, 0xBB, 0xBF]) { return String(data: data.dropFirst(3), encoding: .utf8) }
        if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]) { return String(data: data, encoding: .utf16) }
        if let text = String(data: data, encoding: .utf8) { return text }
        let gb18030 = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(
            CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)))
        if let text = String(data: data, encoding: gb18030) { return text }
        return String(data: data, encoding: .windowsCP1252)
    }

    static func parse(_ text: String) -> [SubtitleCue] {
        let normalised = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        // A blank line ends a cue, including one that holds only spaces or tabs,
        // which some subtitle editors write.
        var blocks: [[String]] = [[]]
        for line in normalised.components(separatedBy: "\n") {
            if line.trimmingCharacters(in: .whitespaces).isEmpty {
                if !(blocks.last?.isEmpty ?? true) { blocks.append([]) }
            } else {
                blocks[blocks.count - 1].append(line)
            }
        }
        var cues: [SubtitleCue] = []
        for lines in blocks {
            guard let timing = lines.firstIndex(where: { $0.contains("-->") }) else { continue }
            let parts = lines[timing].components(separatedBy: "-->")
            guard parts.count == 2, let start = time(parts[0]), let end = time(parts[1]), end > start else { continue }
            let body = stripTags(lines[(timing + 1)...].joined(separator: "\n"))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !body.isEmpty { cues.append(SubtitleCue(start: start, end: end, text: body)) }
        }
        return cues.sorted { $0.start < $1.start }
    }

    /// "00:01:02,500" or "01:02.500", ignoring any cue settings after it.
    static func time(_ raw: String) -> Double? {
        let token = raw.trimmingCharacters(in: .whitespaces).split(separator: " ").first.map(String.init) ?? ""
        let fields = token.replacingOccurrences(of: ",", with: ".").split(separator: ":").map(String.init)
        guard (2...3).contains(fields.count) else { return nil }
        var total = 0.0
        for field in fields {
            guard let value = Double(field) else { return nil }
            total = total * 60 + value
        }
        return total
    }

    /// Removes <i>, </font>, <font …> and {\an8}-style tags. A "<" or "{" that does
    /// not start a tag ("a < b", "{laughs}") is kept as written.
    static func stripTags(_ text: String) -> String {
        let characters = Array(text)
        var out = ""
        var closing: Character? = nil
        for (index, character) in characters.enumerated() {
            if let end = closing {
                if character == end { closing = nil }
                continue
            }
            let next: Character? = index + 1 < characters.count ? characters[index + 1] : nil
            if character == "<", let next, next.isLetter || next == "/" { closing = ">"; continue }
            if character == "{", next == "\\" { closing = "}"; continue }
            out.append(character)
        }
        return out
    }

    /// The cue showing at a moment, if any.
    static func cue(at time: Double, in cues: [SubtitleCue]) -> SubtitleCue? {
        var low = 0, high = cues.count - 1, found = -1
        while low <= high {
            let mid = (low + high) / 2
            if cues[mid].start <= time { found = mid; low = mid + 1 } else { high = mid - 1 }
        }
        var index = found
        while index >= 0 && index >= found - 3 {
            if cues[index].end > time { return cues[index] }
            index -= 1
        }
        return nil
    }

    /// Subtitle files next to a video: "Film.srt", "Film.en.srt", "Film.zh.vtt".
    static func sidecars(for video: URL) -> [URL] {
        let folder = video.deletingLastPathComponent()
        let base = video.deletingPathExtension().lastPathComponent
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path) else { return [] }
        return sidecarNames(for: base, in: names).map { folder.appendingPathComponent($0) }
    }

    /// The subtitle names that belong to a video called `base`, best first: one in a language you
    /// read ("Episode 1.chs.ass" for Chinese), then one with no language in its name, then the rest;
    /// shortest first within each. "Episode 1.srt" and "Episode 1.en.srt" belong to "Episode 1";
    /// "Episode 10.srt" does not.
    static func sidecarNames(for base: String, in names: [String], preferring languages: [String] = Locale.preferredLanguages) -> [String] {
        let wanted = base.lowercased()
        let matching = names.filter { name in
            guard extensions.contains((name as NSString).pathExtension.lowercased()) else { return false }
            let stem = (name as NSString).deletingPathExtension.lowercased()
            return stem == wanted || stem.hasPrefix(wanted + ".")
        }
        func rank(_ name: String) -> Int {
            let tag = String((name as NSString).deletingPathExtension.lowercased().dropFirst(wanted.count))
            let parts = Set(tag.split(whereSeparator: { ".-_& ".contains($0) }).map(String.init))
            if parts.isEmpty { return languages.count * 2 }
            // a file in the script you read (简体 for zh-Hans) before one in the other script (繁體)
            for (i, language) in languages.enumerated() {
                // "zh-Hant" carries the plain "zh" too: a tag naming the other script never counts as yours
                let otherScript = languageNames(language, anyScript: true).subtracting(languageNames(language))
                if !languageNames(language).isDisjoint(with: parts), otherScript.isDisjoint(with: parts) { return i * 2 }
                if !languageNames(language, anyScript: true).isDisjoint(with: parts) { return i * 2 + 1 }
            }
            return languages.count * 2 + 1
        }
        return matching.sorted { (rank($0), $0.count) < (rank($1), $1.count) }
    }

    /// What subtitle files call a language in their names: "en", "eng", "english"; for Chinese also "chs",
    /// "简体" and the like, only those of the script you read unless `anyScript`; for Japanese "jpn", "日本語".
    static func languageNames(_ identifier: String, anyScript: Bool = false) -> Set<String> {
        let language = Locale(identifier: identifier).language
        guard let code = language.languageCode else { return [] }
        var names: Set<String> = [code.identifier.lowercased()]
        if let three = code.identifier(.alpha3) { names.insert(three.lowercased()) }
        if let english = Locale(identifier: "en").localizedString(forLanguageCode: code.identifier) { names.insert(english.lowercased()) }
        if code.identifier == "zh" {
            names.formUnion(["chi", "zho", "中文", "中字"])
            let simplified: Set<String> = ["chs", "sc", "cn", "gb", "hans", "简体", "簡體", "简中", "簡中", "简", "简体中文", "簡體中文"]
            let traditional: Set<String> = ["cht", "tc", "tw", "hk", "big5", "hant", "繁体", "繁體", "繁中", "繁", "繁体中文", "繁體中文"]
            let region = language.region?.identifier
            let readsTraditional = language.script?.identifier == "Hant" || ["TW", "HK", "MO"].contains(region ?? "")
            if anyScript { names.formUnion(simplified.union(traditional)) }
            else { names.formUnion(readsTraditional ? traditional : simplified) }
        }
        if code.identifier == "ja" { names.formUnion(["jp", "jap", "日本語", "日语", "日文", "日字"]) }
        return names
    }

    static func load(_ url: URL) -> [SubtitleCue]? {
        guard let data = try? Data(contentsOf: url), let text = decode(data) else { return nil }
        let cues = parse(text)
        return cues.isEmpty ? nil : cues
    }
}

/// The user's choices, with their defaults.
enum Prefs {
    static let roomLight = "roomLightFollowsVideo"
    static let autoNext = "playNextAutomatically"
    static let subtitleScale = "subtitleScale"

    static func register() {
        UserDefaults.standard.register(defaults: [roomLight: true, autoNext: true, subtitleScale: 1.0])
    }

    static func flag(_ key: String) -> Bool { UserDefaults.standard.bool(forKey: key) }
    static func toggle(_ key: String) { UserDefaults.standard.set(!flag(key), forKey: key) }
}

/// The arithmetic behind the Tonight screen: bars as long as the time left, drawn on a clock.
enum Tonight {
    /// Points per minute so the longest bar fits the width, but never more than `maximum`.
    static func pointsPerMinute(longest minutes: Double, width: Double, maximum: Double = 14) -> Double {
        guard minutes > 0, width > 0 else { return maximum }
        return min(maximum, width / minutes)
    }

    /// The half-hour marks after `now` and up to `minutes` later (21:37 → 22:00, 22:30 …).
    static func halfHours(after now: Date, within minutes: Double, calendar: Calendar = .current) -> [Date] {
        guard minutes > 0 else { return [] }
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: now)
        var start = parts
        start.minute = (parts.minute ?? 0) < 30 ? 30 : 0
        guard var mark = calendar.date(from: start) else { return [] }
        if (parts.minute ?? 0) >= 30 { mark = mark.addingTimeInterval(3600) }
        if mark <= now { mark = mark.addingTimeInterval(1800) }
        let end = now.addingTimeInterval(minutes * 60)
        var marks: [Date] = []
        while mark <= end && marks.count < 48 {
            marks.append(mark)
            mark = mark.addingTimeInterval(1800)
        }
        return marks
    }

    /// The clock time a video would end if started now, in the Mac's own time format (21:44 or 9:44 PM).
    static func clock(_ date: Date, locale: Locale = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    /// The screen's heading for the time of day: the app is made for the evening, but says so honestly.
    static func heading(at date: Date, calendar: Calendar = .current) -> String {
        let hour = calendar.component(.hour, from: date)
        switch hour {
        case 5..<12: return "This morning"
        case 12..<17: return "This afternoon"
        default: return "Tonight"
        }
    }

    /// "4 videos to finish", "1 video to finish".
    static func countLabel(_ count: Int) -> String {
        count == 1 ? "1 video to finish" : "\(count) videos to finish"
    }
}

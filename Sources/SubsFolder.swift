import Foundation

extension Subtitles {
    /// Folders that downloads often keep subtitles in, beside the video.
    static let subsFolderNames: Set<String> = ["subs", "sub", "subtitles", "subtitle", "字幕"]

    /// Subtitles in a "Subs" folder beside the video, used only when none sit next to it:
    /// "Subs/Film.en.srt", or every file in "Subs/Film/" ("2_English.srt", "3_Chinese.srt"),
    /// best first: one naming a language you read, then the shortest name.
    static func subsFolderSidecars(for video: URL, preferring languages: [String] = Locale.preferredLanguages) -> [URL]? {
        let fm = FileManager.default
        let folder = video.deletingLastPathComponent()
        let base = video.deletingPathExtension().lastPathComponent.lowercased()
        func isSubtitle(_ name: String) -> Bool { extensions.contains((name as NSString).pathExtension.lowercased()) }
        func named(_ name: String) -> Bool { name.lowercased().hasPrefix(base) && isSubtitle(name) }
        // Downloads often name the subtitle after another release of the same episode
        // ("Show.S01E02.WEB.en.srt" for "Show.S01E02.1080p.mkv"): the episode tag still matches.
        let tag = episodeTag(base)
        let show = showName(base)
        func sameEpisode(_ name: String) -> Bool {
            guard tag != nil, isSubtitle(name), episodeTag(name) == tag else { return false }
            let other = showName(name)   // the same show: "Show.S01E02" is not "Other.Show.S01E02"'s, nor the reverse
            return other.isEmpty || show.isEmpty || other.contains(show) || show.contains(other)
        }
        func belongs(_ name: String) -> Bool { named(name) || sameEpisode(name) }
        guard let here = try? fm.contentsOfDirectory(atPath: folder.path), !here.contains(where: named) else { return nil }
        let beside = here.filter(belongs).map { folder.appendingPathComponent($0) }
        var found = beside
        for sub in here where beside.isEmpty && subsFolderNames.contains(sub.lowercased()) {
            let subs = folder.appendingPathComponent(sub, isDirectory: true)
            let names = (try? fm.contentsOfDirectory(atPath: subs.path)) ?? []
            found += names.filter(belongs).map { subs.appendingPathComponent($0) }
            for own in names where own.lowercased() == base {
                let dir = subs.appendingPathComponent(own, isDirectory: true)
                found += ((try? fm.contentsOfDirectory(atPath: dir.path)) ?? []).filter(isSubtitle).map { dir.appendingPathComponent($0) }
            }
        }
        guard !found.isEmpty else { return nil }
        let english = Locale(identifier: "en")
        let wanted = languages.compactMap { Locale(identifier: $0).language.languageCode?.identifier }
            .compactMap { english.localizedString(forLanguageCode: $0)?.lowercased() }
        func rank(_ url: URL) -> Int {
            let name = url.lastPathComponent.lowercased()
            return wanted.firstIndex { name.contains($0) } ?? wanted.count
        }
        return found.sorted { (rank($0), $0.lastPathComponent.count) < (rank($1), $1.lastPathComponent.count) }
    }

    /// "S01E02" in a name, as season and episode numbers; nil when there is none.
    static func episodeTag(_ name: String) -> [Int]? {
        guard let match = name.range(of: #"(?i)s(\d{1,2})[ ._-]?e(\d{1,3})(?!\d)"#, options: .regularExpression) else { return nil }
        let numbers = name[match].split { !$0.isNumber }.compactMap { Int($0) }
        return numbers.count == 2 ? numbers : nil
    }

    /// The letters and digits before the episode tag: "Show.S01E02.1080p" gives "show".
    static func showName(_ name: String) -> String {
        let lower = name.lowercased()
        let head = lower.range(of: #"s\d{1,2}[ ._-]?e\d{1,3}"#, options: .regularExpression).map { String(lower[..<$0.lowerBound]) } ?? lower
        return head.filter { $0.isLetter || $0.isNumber }
    }

    /// Self-test: finds "Subs/Film.srt" and picks English from "Subs/Film/", but not when a file sits beside the video.
    static func subsFolderSample() -> Bool {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("tonight-subs-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: root) }
        func make(_ path: String) { let u = root.appendingPathComponent(path); try? fm.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true); fm.createFile(atPath: u.path, contents: Data()) }
        ["A/Film.mp4", "A/Subs/Film.srt", "A/Subs/Other.srt",
         "B/Show.mkv", "B/Subs/Show/4_Thai.srt", "B/Subs/Show/2_English.srt", "B/Subs/Show/21_Chinese.srt",
         "C/Clip.mp4", "C/Clip.srt", "C/Subs/Clip.srt",
         "D/Show.S01E02.1080p.mkv", "D/Show.S01E02.WEB-DL.en.srt", "D/Show.S01E12.WEB-DL.en.srt",
         "E/Show.S02E05.720p.mkv", "E/Subs/show s02e05 chinese.srt", "E/Subs/show s02e06 chinese.srt",
         "F/Alpha.S01E02.1080p.mkv", "F/Beta.S01E02.WEB.en.srt"].forEach(make)
        let a = sidecars(for: root.appendingPathComponent("A/Film.mp4")).map(\.lastPathComponent)
        let b = subsFolderSidecars(for: root.appendingPathComponent("B/Show.mkv"), preferring: ["en"])?.first?.lastPathComponent
        let c = sidecars(for: root.appendingPathComponent("C/Clip.mp4")).map { $0.deletingLastPathComponent().lastPathComponent }
        let chinese = subsFolderSidecars(for: root.appendingPathComponent("B/Show.mkv"), preferring: ["zh-Hans"])?.first?.lastPathComponent
        let d = sidecars(for: root.appendingPathComponent("D/Show.S01E02.1080p.mkv")).map(\.lastPathComponent)
        let e = sidecars(for: root.appendingPathComponent("E/Show.S02E05.720p.mkv")).map(\.lastPathComponent)
        let f = sidecars(for: root.appendingPathComponent("F/Alpha.S01E02.1080p.mkv"))
        return f.isEmpty && d == ["Show.S01E02.WEB-DL.en.srt"] && e == ["show s02e05 chinese.srt"] && a == ["Film.srt"] && b == "2_English.srt" && c == ["C"] && chinese == "21_Chinese.srt"
    }
}

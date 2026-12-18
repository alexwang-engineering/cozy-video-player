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
        func belongs(_ name: String) -> Bool { name.lowercased().hasPrefix(base) && isSubtitle(name) }
        guard let here = try? fm.contentsOfDirectory(atPath: folder.path), !here.contains(where: belongs) else { return nil }
        var found: [URL] = []
        for sub in here where subsFolderNames.contains(sub.lowercased()) {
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

    /// Self-test: finds "Subs/Film.srt" and picks English from "Subs/Film/", but not when a file sits beside the video.
    static func subsFolderSample() -> Bool {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("tonight-subs-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: root) }
        func make(_ path: String) { let u = root.appendingPathComponent(path); try? fm.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true); fm.createFile(atPath: u.path, contents: Data()) }
        ["A/Film.mp4", "A/Subs/Film.srt", "A/Subs/Other.srt",
         "B/Show.mkv", "B/Subs/Show/4_Thai.srt", "B/Subs/Show/2_English.srt", "B/Subs/Show/21_Chinese.srt",
         "C/Clip.mp4", "C/Clip.srt", "C/Subs/Clip.srt"].forEach(make)
        let a = sidecars(for: root.appendingPathComponent("A/Film.mp4")).map(\.lastPathComponent)
        let b = subsFolderSidecars(for: root.appendingPathComponent("B/Show.mkv"), preferring: ["en"])?.first?.lastPathComponent
        let c = sidecars(for: root.appendingPathComponent("C/Clip.mp4")).map { $0.deletingLastPathComponent().lastPathComponent }
        let chinese = subsFolderSidecars(for: root.appendingPathComponent("B/Show.mkv"), preferring: ["zh-Hans"])?.first?.lastPathComponent
        return a == ["Film.srt"] && b == "2_English.srt" && c == ["C"] && chinese == "21_Chinese.srt"
    }
}

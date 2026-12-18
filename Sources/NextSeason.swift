import Foundation

extension Series {
    /// After the last episode in "Season 1", the first video in "Season 2", the next season folder
    /// beside it. Folders count as seasons when their names differ only in the number and say
    /// season ("Season 1", "S01", "Staffel 2", "第一季"), so "Trip 2019" does not lead into "Trip 2020".
    static func nextSeason(after url: URL) -> URL? {
        let folder = url.deletingLastPathComponent()
        let parent = folder.deletingLastPathComponent()
        let current = folder.lastPathComponent
        guard isSeason(current),
              let siblings = try? FileManager.default.contentsOfDirectory(atPath: parent.path) else { return nil }
        let seasons = siblings.filter { isSeason($0) && template($0) == template(current) }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        guard let index = seasons.firstIndex(of: current) else { return nil }
        for name in seasons.dropFirst(index + 1) {
            let next = parent.appendingPathComponent(name, isDirectory: true)
            let videos = ((try? FileManager.default.contentsOfDirectory(atPath: next.path)) ?? [])
                .filter(VideoKind.isVideoName)
                .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            if let first = videos.first { return next.appendingPathComponent(first) }
        }
        return nil
    }

    private static let numerals = Set("0123456789一二三四五六七八九十零两")

    private static func template(_ name: String) -> String {
        String(name.lowercased().filter { !numerals.contains($0) })
    }

    private static func isSeason(_ name: String) -> Bool {
        guard name.contains(where: numerals.contains) else { return false }
        let words = ["season", "series", "saison", "staffel", "temporada", "stagione", "季"]
        let lower = name.lowercased()
        return words.contains { lower.contains($0) } || lower.range(of: #"(^|[^a-z])s\d+($|[^a-z0-9])"#, options: .regularExpression) != nil
    }

    /// Self-test: Season 1 leads into Season 2, then Season 10; the last season and a year folder lead nowhere.
    static func nextSeasonSample() -> Bool {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("tonight-seasons-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: root) }
        for path in ["Show/Season 1/E1.mp4", "Show/Season 1/E2.mp4", "Show/Season 2/E1.mp4", "Show/Season 2/notes.txt",
                     "Show/Season 10/E1.mp4", "Show/Extras/a.mp4", "剧/第一季/1.mp4", "剧/第二季/1.mp4",
                     "Trips/Trip 2019/a.mp4", "Trips/Trip 2020/a.mp4"] {
            let u = root.appendingPathComponent(path)
            try? fm.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
            fm.createFile(atPath: u.path, contents: Data())
        }
        func after(_ path: String) -> String? {
            next(after: root.appendingPathComponent(path)).map { $0.pathComponents.suffix(2).joined(separator: "/") }
        }
        return after("Show/Season 1/E1.mp4") == "Season 1/E2.mp4"
            && after("Show/Season 1/E2.mp4") == "Season 2/E1.mp4"
            && after("Show/Season 2/E1.mp4") == "Season 10/E1.mp4"
            && after("Show/Season 10/E1.mp4") == nil
            && after("剧/第一季/1.mp4") == "第二季/1.mp4"
            && after("Trips/Trip 2019/a.mp4") == nil
    }
}

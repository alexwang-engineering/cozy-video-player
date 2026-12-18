import Foundation

/// Checks the plain logic in Library.swift. Run with `Tonight --self-test`;
/// build.sh runs it after every build and stops if anything fails.
enum SelfTest {
    static func run() -> Int32 {
        var failures = 0
        func check(_ condition: Bool, _ name: String) {
            if condition { print("  ok    \(name)") } else { failures += 1; print("  FAIL  \(name)") }
        }

        let suite = "tonight-selftest-\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            print("  FAIL  could not open a test settings store")
            return 1
        }
        defer { defaults.removePersistentDomain(forName: suite) }

        // File types
        check(VideoKind.isVideo(URL(fileURLWithPath: "/tmp/a.MP4")), "upper-case extension is accepted")
        check(VideoKind.isVideo(URL(fileURLWithPath: "/tmp/a.mkv")), "mkv is accepted")
        check(!VideoKind.isVideo(URL(fileURLWithPath: "/tmp/a.txt")), "text file is refused")
        check(!VideoKind.isVideo(URL(string: "https://example.com/a.mp4")!), "web address is refused")

        // Time
        check(formatTime(0) == "0:00", "zero seconds")
        check(formatTime(123.9) == "2:03", "minutes and seconds")
        check(formatTime(3723) == "1:02:03", "hours")
        check(formatTime(.nan) == "0:00", "not-a-number is shown as zero")

        // Speed, volume and skipping
        check(Playback.speedLabel(1.0) == "Normal", "normal speed label")
        check(Playback.speedLabel(1.5) == "1.5×", "faster speed label")
        check(Playback.steppedVolume(0.95, up: true) == 1.0, "volume stops at full")
        check(Playback.steppedVolume(0.05, up: false) == 0.0, "volume stops at silent")
        check(Playback.skipTarget(from: 4, by: -10, duration: 100) == 0, "skip back stops at the start")
        check(Playback.skipTarget(from: 95, by: 10, duration: 100) == 100, "skip forward stops at the end")

        // Resume
        check(!ResumeStore.isWorthKeeping(position: 3, duration: 600), "first seconds are not remembered")
        check(!ResumeStore.isWorthKeeping(position: 595, duration: 600), "the very end is not remembered")
        check(ResumeStore.isWorthKeeping(position: 120, duration: 600), "the middle is remembered")

        let store = ResumeStore(defaults: defaults)
        let film = URL(fileURLWithPath: "/tmp/film.mp4")
        store.save(position: 120, duration: 600, for: film)
        check(store.position(for: film) == 120, "saved position is read back")
        store.save(position: 598, duration: 600, for: film)
        check(store.position(for: film) == nil, "finishing a video forgets its position")
        for i in 0..<(ResumeStore.limit + 5) {
            store.save(position: 60, duration: 600, for: URL(fileURLWithPath: "/tmp/v\(i).mp4"),
                       now: Date(timeIntervalSince1970: Double(i)))
        }
        check(store.position(for: URL(fileURLWithPath: "/tmp/v0.mp4")) == nil, "oldest positions are dropped at the limit")
        check(store.position(for: URL(fileURLWithPath: "/tmp/v\(ResumeStore.limit + 4).mp4")) == 60, "newest position is kept")

        // Recent files
        let recent = RecentFiles(defaults: defaults)
        for i in 0..<10 { recent.note(URL(fileURLWithPath: "/tmp/r\(i).mp4")) }
        check(recent.paths.count == RecentFiles.limit, "recent list is capped")
        check(recent.paths.first == "/tmp/r9.mp4", "newest file is first")
        recent.note(URL(fileURLWithPath: "/tmp/r5.mp4"))
        check(recent.paths.first == "/tmp/r5.mp4" && recent.paths.filter { $0 == "/tmp/r5.mp4" }.count == 1,
              "reopening a file moves it to the top without a duplicate")
        recent.clear()
        check(recent.paths.isEmpty, "recent list can be cleared")


        // Time left
        check(timeLeftLabel(position: 600, duration: 2000) == "23 min left", "minutes left")
        check(timeLeftLabel(position: 0, duration: 3900) == "1 hr 5 min left", "hours and minutes left")
        check(timeLeftLabel(position: 3570, duration: 3600) == "Under a minute left", "last minute")
        check(timeLeftLabel(position: 723, duration: 0) == "Stopped at 12:03", "unknown length")
        check(stableKey("/a/b.mp4") == stableKey("/a/b.mp4") && stableKey("/a/b.mp4") != stableKey("/a/c.mp4"), "stable key")

        // Continue watching
        let shelfStore = ResumeStore(defaults: defaults)
        shelfStore.save(position: 100, duration: 1000, for: URL(fileURLWithPath: "/tmp/old.mp4"), now: Date(timeIntervalSince1970: 1_000_000))
        shelfStore.save(position: 200, duration: 1000, for: URL(fileURLWithPath: "/tmp/new.mp4"), now: Date(timeIntervalSince1970: 2_000_000))
        let shelf = shelfStore.entries()
        check(shelf.first?.path == "/tmp/new.mp4" && shelf.first?.duration == 1000, "most recent video comes first, with its length")

        // Next episode
        let folder = ["Show S01E10.mp4", "Show S01E2.mp4", "Show S01E1.mp4", "notes.txt", ".hidden.mp4", "cover.jpg"]
        check(Series.next(after: "Show S01E1.mp4", in: folder) == "Show S01E2.mp4", "episode 2 follows episode 1")
        check(Series.next(after: "Show S01E2.mp4", in: folder) == "Show S01E10.mp4", "episode 10 follows episode 2, not 1")
        check(Series.next(after: "Show S01E10.mp4", in: folder) == nil, "nothing after the last episode")

        // Subtitles
        let srt = "1\r\n00:00:01,000 --> 00:00:03,500\r\n<i>Hello</i> there\r\n\r\n2\r\n00:00:04,000 --> 00:00:05,000\r\nSecond line\r\nand more\r\n"
        let cues = Subtitles.parse(srt)
        check(cues.count == 2, "two cues read from an srt file")
        check(cues.first == SubtitleCue(start: 1, end: 3.5, text: "Hello there"), "times and tags handled")
        check(Subtitles.cue(at: 2, in: cues)?.text == "Hello there", "cue shown inside its time")
        check(Subtitles.cue(at: 3.7, in: cues) == nil, "nothing shown between cues")
        check(Subtitles.cue(at: 4.5, in: cues)?.text == "Second line\nand more", "two-line cue")
        let vtt = "WEBVTT\n\n00:01.000 --> 00:02.000 align:start\n{\\an8}Top\n"
        check(Subtitles.parse(vtt).first == SubtitleCue(start: 1, end: 2, text: "Top"), "vtt file with settings")
        let spaced = "1\n00:00:01,000 --> 00:00:02,000\nOne\n \n2\n00:00:03,000 --> 00:00:04,000\nTwo\n"
        check(Subtitles.parse(spaced).map(\.text) == ["One", "Two"], "a blank line holding a space still ends a cue")
        check(Subtitles.stripTags("<b>a</b> < b {laughs} {\\an8}c") == "a < b {laughs} c", "only real tags are removed")
        let subtitleNames = ["Episode 1.mp4", "Episode 10.srt", "Episode 1.en.srt", "episode 1.SRT", "Episode 12.vtt", "Episode 1 notes.txt"]
        check(Subtitles.sidecarNames(for: "Episode 1", in: subtitleNames, preferring: ["de"]) == ["episode 1.SRT", "Episode 1.en.srt"], "episode 1 does not take episode 10's subtitles")
        check(Subtitles.sidecarNames(for: "Episode 2", in: subtitleNames).isEmpty, "no subtitles found when none match")
        let languages = ["Show.en.srt", "Show.srt", "Show.chs&eng.srt", "Show.fr.srt"]
        check(Subtitles.sidecarNames(for: "Show", in: languages, preferring: ["zh-Hans-GB", "en-GB"]) == ["Show.chs&eng.srt", "Show.en.srt", "Show.srt", "Show.fr.srt"],
              "subtitles in the languages you read come first, in your order")
        check(Subtitles.sidecarNames(for: "Show", in: languages, preferring: ["de"]).first == "Show.srt",
              "with none in your language, one with no language in its name comes first")
        check(Subtitles.sidecarNames(for: "Show", in: ["Show.English.srt", "Show.简体.srt"], preferring: ["en"]).first == "Show.English.srt",
              "a language written out in full is understood")
        let scripts = ["Film.繁體.srt", "Film.简体.srt", "Film.srt"]
        check(Subtitles.sidecarNames(for: "Film", in: scripts, preferring: ["zh-Hans-CN"]).first == "Film.简体.srt",
              "Simplified Chinese before Traditional for someone who reads Simplified")
        check(Subtitles.sidecarNames(for: "Film", in: scripts, preferring: ["zh-Hant-TW"]).first == "Film.繁體.srt",
              "Traditional Chinese before Simplified for someone who reads Traditional")
        check(Subtitles.sidecarNames(for: "Film", in: ["Film.srt", "Film.cht.srt"], preferring: ["zh-Hans-CN"]).first == "Film.cht.srt",
              "Chinese in the other script still comes before a file with no language")
        check(Subtitles.sidecarNames(for: "Film", in: ["Film.en.srt", "Film.日本語.srt"], preferring: ["ja-JP", "en"]).first == "Film.日本語.srt",
              "Japanese written as 日本語 is understood")
        check(Subtitles.sidecarNames(for: "Film", in: ["Film.zh-Hant.srt", "Film.zh-Hans.srt"], preferring: ["zh-Hans-CN"]).first == "Film.zh-Hans.srt"
              && Subtitles.sidecarNames(for: "Film", in: ["Film.zh-Hans.srt", "Film.zh-Hant.srt"], preferring: ["zh-Hant-TW"]).first == "Film.zh-Hant.srt",
              "zh-Hans and zh-Hant follow the script you read")
        check(Subtitles.sidecarNames(for: "Film", in: ["Film.srt", "Film.繁體中文.srt", "Film.简体中文.srt"], preferring: ["zh-Hans-CN"]) == ["Film.简体中文.srt", "Film.繁體中文.srt", "Film.srt"],
              "简体中文 and 繁體中文 are understood")
        let chinese = "1\n00:00:01,000 --> 00:00:02,000\n你好\n"
        let gb = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)))
        if let data = chinese.data(using: gb) {
            check(Subtitles.decode(data).map(Subtitles.parse)?.first?.text == "你好", "Chinese subtitles saved as GB18030")
        } else {
            check(false, "could not make a GB18030 sample")
        }

        // Tonight
        check(Tonight.pointsPerMinute(longest: 10, width: 700) == 14, "short bars keep the full scale")
        check(Tonight.pointsPerMinute(longest: 100, width: 700) == 7, "long bars shrink to fit the width")
        var london = Calendar(identifier: .gregorian)
        london.timeZone = TimeZone(identifier: "Europe/London")!
        let evening = london.date(from: DateComponents(year: 2026, month: 12, day: 13, hour: 21, minute: 37))!
        let marks = Tonight.halfHours(after: evening, within: 60, calendar: london).map { london.component(.minute, from: $0) }
        check(marks == [0, 30], "half-hour marks after 21:37 are 22:00 and 22:30")
        let onTheHour = london.date(from: DateComponents(year: 2026, month: 12, day: 13, hour: 22, minute: 0))!
        check(Tonight.halfHours(after: onTheHour, within: 30, calendar: london).count == 1, "a mark exactly now is skipped")
        check(Tonight.clock(evening.addingTimeInterval(7 * 60), locale: Locale(identifier: "en_GB")).hasPrefix("21:44"), "ends at 21:44")
        check(Tonight.heading(at: evening, calendar: london) == "Tonight", "21:37 is tonight")
        check(Tonight.heading(at: evening.addingTimeInterval(-6 * 3600), calendar: london) == "This afternoon", "15:37 is this afternoon")
        check(Tonight.heading(at: evening.addingTimeInterval(4 * 3600), calendar: london) == "Tonight", "01:37 is still tonight")
        check(Tonight.countLabel(1) == "1 video to finish" && Tonight.countLabel(4) == "4 videos to finish", "count wording")

        // The same file reached through a symbolic link is one video, not two
        let manager = FileManager.default
        let base = manager.temporaryDirectory.appendingPathComponent("tonight-selftest-\(ProcessInfo.processInfo.processIdentifier)")
        let real = base.appendingPathComponent("real"), link = base.appendingPathComponent("link")
        try? manager.createDirectory(at: real, withIntermediateDirectories: true)
        try? manager.createSymbolicLink(at: link, withDestinationURL: real)
        manager.createFile(atPath: real.appendingPathComponent("a.mp4").path, contents: Data())
        let linkStore = ResumeStore(defaults: UserDefaults(suiteName: "tonight-selftest-link")!)
        linkStore.save(position: 100, duration: 1000, for: link.appendingPathComponent("a.mp4"))
        check(linkStore.position(for: real.appendingPathComponent("a.mp4")) == 100, "position found through a linked folder")
        linkStore.forget(real.appendingPathComponent("a.mp4"))
        check(linkStore.entries().isEmpty, "forgetting by the real path removes it")
        UserDefaults.standard.removePersistentDomain(forName: "tonight-selftest-link")
        try? manager.removeItem(at: base)

        print(failures == 0 ? "Self-test passed." : "Self-test failed: \(failures) problem(s).")
        return failures == 0 ? 0 : 1
    }
}

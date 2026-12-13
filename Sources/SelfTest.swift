import Foundation

/// Checks the plain logic in Library.swift. Run with `CozyVideoPlayer --self-test`;
/// build.sh runs it after every build and stops if anything fails.
enum SelfTest {
    static func run() -> Int32 {
        var failures = 0
        func check(_ condition: Bool, _ name: String) {
            if condition { print("  ok    \(name)") } else { failures += 1; print("  FAIL  \(name)") }
        }

        let suite = "cozy-self-test-\(UUID().uuidString)"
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

        print(failures == 0 ? "Self-test passed." : "Self-test failed: \(failures) problem(s).")
        return failures == 0 ? 0 : 1
    }
}

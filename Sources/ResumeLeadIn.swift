import Foundation

extension ResumeStore {
    /// Carrying on starts a few seconds before where you stopped, so the sentence you were in
    /// is heard again from its start instead of from the middle of a word.
    static let leadIn: Double = 5
    /// Opened again within a minute (closed by mistake, or just checking): carry on exactly, so
    /// opening and closing a video does not walk its place back 5 seconds each time.
    static let leadInAfter: Double = 60

    static func startPoint(_ position: Double, stoppedAgo: Double?) -> Double {
        guard let stoppedAgo, stoppedAgo >= leadInAfter else { return position }
        return max(0, position - leadIn)
    }

    func startPoint(_ position: Double, for url: URL, now: Date = Date()) -> Double {
        let saved = entries().first { $0.path == Self.key(url) || $0.path == url.path }?.savedAt
        return Self.startPoint(position, stoppedAgo: saved.map { now.timeIntervalSince1970 - $0 })
    }

    /// Self-test: 5 seconds back after a while away, never before the start, not when opened again at once.
    static func leadInSample() -> Bool {
        startPoint(723, stoppedAgo: 3600) == 718 && startPoint(3, stoppedAgo: 3600) == 0
            && startPoint(723, stoppedAgo: 10) == 723 && startPoint(723, stoppedAgo: nil) == 723
    }
}
